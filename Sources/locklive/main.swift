// Listens while I dictate, and reports when I spoke. live/live.py starts this and turns my speech into text.
//
//   locklive <folder>
//
// Commands arrive as lines on stdin, and every answer is one line of JSON on stdout:
//   enroll <seconds>      record my voice from the microphone
//   enroll-file <path>    use a recording instead
//   start, stop           record one dictation from the microphone
//   play <path>           pretend a recording is the microphone, at real speed
//   forget                drop everything learned since enrollment

import AVFoundation
import FluidModels
import Foundation
import LockCore
import VoiceprintGate

enum LiveError: Error, CustomStringConvertible {
    case noMicrophone, microphoneDenied, notEnrolled, tooLittleSpeech(Double), notRecording, unknown(String)

    var description: String {
        switch self {
        case .noMicrophone: "No microphone found."
        case .microphoneDenied: "No access to the microphone. Allow it in System Settings > Privacy & Security > Microphone."
        case .notEnrolled: "Enroll first."
        case .tooLittleSpeech(let seconds): String(format: "Only heard %.0f s of speech. Try again, a bit louder.", seconds)
        case .notRecording: "Not recording."
        case .unknown(let command): "Unknown command: \(command)"
        }
    }
}

func send(_ message: [String: Any]) {
    guard var line = try? JSONSerialization.data(withJSONObject: message) else { return }
    line.append(UInt8(ascii: "\n"))
    FileHandle.standardOutput.write(line)
}

func seconds(since start: ContinuousClock.Instant) -> Double { (ContinuousClock.now - start) / .seconds(1) }

/// The microphone as a stream of 16 kHz samples.
final class Microphone {
    private let engine = AVAudioEngine()
    private var continuation: AsyncStream<[Float]>.Continuation?

    func start() async throws -> AsyncStream<[Float]> {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw LiveError.microphoneDenied }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, let converter = LiveConverter(from: format) else { throw LiveError.noMicrophone }
        let (stream, continuation) = AsyncStream.makeStream(of: [Float].self)
        self.continuation = continuation
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
            continuation.yield(converter.samples(from: buffer))
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        return stream
    }

    func stop() async {
        // The last words are still on their way from the microphone.
        try? await Task.sleep(for: .milliseconds(120))
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        continuation?.finish()
        continuation = nil
    }
}

/// Plays a file at real speed through the same conversion as the microphone.
func play(_ url: URL) throws -> AsyncStream<[Float]> {
    let file = try AVAudioFile(forReading: url)
    guard let converter = LiveConverter(from: file.processingFormat) else { throw AudioError.unreadable(url) }
    let frames = AVAudioFrameCount(file.processingFormat.sampleRate / 10)
    let (stream, continuation) = AsyncStream.makeStream(of: [Float].self)
    nonisolated(unsafe) let source = file
    Task.detached {
        let start = ContinuousClock.now
        var sent = 0
        while source.framePosition < source.length,
            let buffer = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: frames),
            (try? source.read(into: buffer, frameCount: frames)) != nil, buffer.frameLength > 0
        {
            sent += 1
            try? await Task.sleep(until: start + .milliseconds(100 * sent))
            continuation.yield(converter.samples(from: buffer))
        }
        continuation.finish()
    }
    return stream
}

actor Session {
    private let folder: URL
    private let engine: FluidModels
    private let tracker: StreamingSpeakerTracker
    private var voice: LearnedVoice?
    private var listening: Task<(AudioClip, Double), Error>?

    private var enrollmentFile: URL { folder.appending(path: "enroll.wav") }
    private var voiceFile: URL { folder.appending(path: "voice.json") }

    init(folder: URL, models: URL) async throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        engine = try await FluidModels(directory: models)
        tracker = try await StreamingSpeakerTracker(directory: models, variant: "dih3")
        if let data = try? Data(contentsOf: voiceFile), let clip = try? AudioClip(contentsOf: enrollmentFile) {
            voice = try JSONDecoder().decode(LearnedVoice.self, from: data)
            await tracker.enroll(clip)
            try await tracker.begin()
        }
    }

    func reportReady(new: Int = 0) {
        send(["event": "ready", "enrolled": voice != nil, "learned": voice?.pieces ?? 0, "new": new])
    }

    /// Gets ready again after something went wrong.
    func recover() async {
        listening = nil
        if voice != nil { try? await tracker.begin() }
    }

    private func save() throws { try JSONEncoder().encode(voice).write(to: voiceFile, options: .atomic) }

    func enroll(_ clip: AudioClip) async throws {
        let speech = try await engine.speech(in: clip).reduce(0) { $0 + $1.count }
        let heard = Double(speech) / Double(AudioClip.sampleRate)
        guard heard >= 6 else { throw LiveError.tooLittleSpeech(heard) }
        voice = LearnedVoice(enrollment: try await averageVoiceprint(of: clip, with: engine))
        try clip.write(to: enrollmentFile)
        try save()
        await tracker.enroll(clip)
        try await tracker.begin()
    }

    func forget() throws {
        voice?.forget()
        try save()
    }

    /// Labels speakers while the audio arrives, so little is left to do when I stop.
    func listen(to stream: AsyncStream<[Float]>) throws {
        guard voice != nil else { throw LiveError.notEnrolled }
        let tracker = tracker
        listening = Task {
            var clip = AudioClip(samples: [])
            var waiting: [Float] = []
            var busy = 0.0
            let step = AudioClip.sampleRate / 10
            for await samples in stream {
                clip.samples += samples
                waiting += samples
                while waiting.count >= step {
                    let start = ContinuousClock.now
                    try await tracker.add(Array(waiting.prefix(step)))
                    waiting.removeFirst(step)
                    busy += seconds(since: start)
                }
            }
            if !waiting.isEmpty { try await tracker.add(waiting) }
            return (clip, busy)
        }
    }

    /// Reports what I said as soon as it is known, then learns from it and gets ready for the next one.
    func finish() async throws {
        guard let listening, let voice else { throw LiveError.notRecording }
        self.listening = nil
        let (clip, busy) = try await listening.value
        var mark = ContinuousClock.now
        func lap() -> Double {
            defer { mark = .now }
            return seconds(since: mark)
        }

        let speakers = try await tracker.finish().filter { !$0.ranges.isEmpty }
        let labelling = lap()
        var matches: [SpeakerMatch] = []
        var alone: [AudioClip] = []
        for (index, speaker) in speakers.enumerated() {
            let others = speakers.enumerated().filter { $0.offset != index }.flatMap(\.element.ranges)
            let solo = LockCore.alone(speaker.ranges, without: others, in: clip)
            let match = solo.duration >= 1
                ? try await cosineSimilarity(voice.voiceprint, engine.voiceprint(of: solo)) : nil
            alone.append(solo)
            matches.append(SpeakerMatch(enrolled: speaker.enrolled, match: match))
        }
        let me = pickMe(from: matches)
        let checking = lap()

        let audio = folder.appending(path: "last.wav")
        try? FileManager.default.removeItem(at: audio)
        if !clip.samples.isEmpty { try clip.write(to: audio) }
        let rate = Double(AudioClip.sampleRate)
        send([
            "event": "heard", "audio": audio.path, "seconds": clip.duration, "loudness": clip.loudness,
            "labels": speakers.enumerated().flatMap { index, speaker in
                speaker.ranges.map { [me.contains(index) ? "me" : "other", Double($0.lowerBound) / rate, Double($0.upperBound) / rate] as [Any] }
            },
            "speakers": matches.enumerated().map { index, match in
                ["me": me.contains(index), "linked": match.enrolled, "match": match.match.map { $0 as Any } ?? NSNull()] as [String: Any]
            },
            "timings": ["labels_while_talking": busy, "labels_finish": labelling, "voice_check": checking, "save": lap()],
        ])

        // Learn only when nobody else is heard. A quiet second voice can hide in pieces labelled as mine alone,
        // and learning from those makes that person match better.
        var updated = voice
        var learned = 0
        for index in me where speakers.count == 1 {
            for range in chunks(of: [0..<alone[index].samples.count]) where range.count >= 3 * AudioClip.sampleRate {
                let print = try await engine.voiceprint(of: alone[index][range])
                if updated.learn(print, match: try cosineSimilarity(updated.voiceprint, print)) { learned += 1 }
            }
        }
        if learned > 0 {
            self.voice = updated
            try save()
        }
        try await tracker.begin()
        reportReady(new: learned)
    }
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: locklive <folder>\n".utf8))
    exit(1)
}
setvbuf(stdout, nil, _IONBF, 0)
do {
    let session = try await Session(
        folder: URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true),
        models: URL(fileURLWithPath: "models", isDirectory: true))
    let microphone = Microphone()
    await session.reportReady()
    while let line = readLine() {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        do {
            switch (parts.first, parts.count) {
            case ("enroll", 2):
                let length = Double(parts[1]) ?? 10
                let stream = try await microphone.start()
                send(["event": "recording"])
                var clip = AudioClip(samples: [])
                for await samples in stream {
                    clip.samples += samples
                    if clip.duration >= length { break }
                }
                await microphone.stop()
                try await session.enroll(clip)
                await session.reportReady()
            case ("enroll-file", 2):
                let clip = try AudioClip(contentsOf: URL(fileURLWithPath: parts[1]))
                try await session.enroll(clip[0..<10 * AudioClip.sampleRate])
                await session.reportReady()
            case ("start", 1):
                try await session.listen(to: microphone.start())
                send(["event": "recording"])
            case ("stop", 1):
                await microphone.stop()
                try await session.finish()
            case ("play", 2):
                try await session.listen(to: play(URL(fileURLWithPath: parts[1])))
                try await session.finish()
            case ("forget", 1):
                try await session.forget()
                await session.reportReady()
            default: throw LiveError.unknown(line)
            }
        } catch {
            await session.recover()
            send(["event": "error", "message": "\(error)"])
        }
    }
} catch {
    send(["event": "error", "message": "\(error)"])
    exit(1)
}
