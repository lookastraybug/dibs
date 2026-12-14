import FluidModels
import Foundation
import LockCore
import VoiceprintGate

private func seconds(since start: ContinuousClock.Instant) -> Double { (ContinuousClock.now - start) / .seconds(1) }

/// One dictation: who spoke when, and which of them is me.
public struct Heard: Sendable {
    public struct Speaker: Sendable {
        public var isMe: Bool
        public var linked: Bool
        public var match: Float?
        public var ranges: [Range<Int>]
    }

    public var clip: AudioClip
    public var speakers: [Speaker]
    public var timings: [String: Double]

    /// Plain values for JSON, in the shape the Python side expects.
    public var labels: [[Any]] {
        let rate = Double(AudioClip.sampleRate)
        return speakers.flatMap { speaker in
            speaker.ranges.map { [speaker.isMe ? "me" : "other", Double($0.lowerBound) / rate, Double($0.upperBound) / rate] }
        }
    }

    public var matches: [[String: Any]] {
        speakers.map { ["me": $0.isMe, "linked": $0.linked, "match": $0.match.map { $0 as Any } ?? NSNull()] }
    }
}

/// Knows my voice, follows who is speaking while I dictate, and learns from dictations where only I am heard.
public actor ListeningSession {
    private nonisolated let folder: URL
    private let engine: FluidModels
    private let tracker: StreamingSpeakerTracker
    private var voice: LearnedVoice?
    private var latest: Heard?
    private var listening: Task<(AudioClip, Double), Error>?
    private var showing: Task<Void, Never>?
    private var reading: ReadAlong?
    private let read: Reader

    public nonisolated var enrollmentFile: URL { folder.appending(path: "enroll.wav") }
    private var voiceFile: URL { folder.appending(path: "voice.json") }

    public var isEnrolled: Bool { voice != nil }
    public var learned: Int { voice?.pieces ?? 0 }

    /// Whether `getModels` has finished before.
    public static func hasModels(in folder: URL) -> Bool {
        FluidModels.areDownloaded(in: folder) && FileManager.default.fileExists(atPath: folder.appending(path: "ls-eend/dih3").path)
    }

    /// Downloads what is missing. `progress` goes from 0 to 1.
    public static func getModels(in folder: URL, progress: @escaping @Sendable (Double) -> Void) async throws {
        _ = try await StreamingSpeakerTracker(directory: folder, variant: "dih3")
        try Task.checkCancellation()
        _ = try await FluidModels(directory: folder, download: true) { progress(0.1 + 0.9 * $0) }
    }

    /// `read` writes the rough text. Without it Parakeet does, which then has to be loaded too.
    public init(folder: URL, models: URL, read: Reader? = nil) async throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let engine = try await FluidModels(directory: models, reads: read == nil)
        self.engine = engine
        self.read = read ?? { clip, _ in try await engine.text(for: clip) }
        tracker = try await StreamingSpeakerTracker(directory: models, variant: "dih3")
        if let data = try? Data(contentsOf: voiceFile), let clip = try? AudioClip(contentsOf: enrollmentFile) {
            voice = try JSONDecoder().decode(LearnedVoice.self, from: data)
            await tracker.enroll(clip)
            try await tracker.begin()
        }
    }

    /// Gets ready again after something went wrong.
    public func recover() async {
        listening = nil
        showing?.cancel()
        if voice != nil { try? await tracker.begin() }
    }

    private func save() throws { try JSONEncoder().encode(voice).write(to: voiceFile, options: .atomic) }

    public func enroll(_ clip: AudioClip) async throws {
        let speech = try await engine.speech(in: clip).reduce(0) { $0 + $1.count }
        let heard = Double(speech) / Double(AudioClip.sampleRate)
        guard heard >= 6 else { throw ListeningError.tooLittleSpeech(heard) }
        voice = LearnedVoice(enrollment: try await averageVoiceprint(of: clip, with: engine))
        try clip.write(to: enrollmentFile)
        try save()
        await tracker.enroll(clip)
        try await tracker.begin()
    }

    /// Records someone reading `script`, for as long as they need. Give the result to `enroll`.
    public func readAloud(
        _ script: String, from stream: AsyncStream<[Float]>, progress: @escaping @Sendable (ReadAlong) -> Void
    ) async throws -> AudioClip {
        reading = ReadAlong(script: script)
        let live = LiveText(engine: engine, voiceprint: nil, read: read)
        let following = Task { await live.run { await self.follow($0, progress) } }
        defer {
            following.cancel()
            reading = nil
        }
        var clip = AudioClip(samples: [])
        for await samples in stream {
            clip.samples += samples
            await live.add(samples)
            if reading?.isDone == true { break }
        }
        try Task.checkCancellation()
        return try await withoutPauses(clip)
    }

    private func follow(_ update: LiveText.Update, _ progress: @Sendable (ReadAlong) -> Void) {
        reading?.hear(update.text, speech: update.speech, quiet: update.quiet)
        if let reading { progress(reading) }
    }

    /// Long silences would count as part of my voice, so keep only a short one between phrases.
    private func withoutPauses(_ clip: AudioClip) async throws -> AudioClip {
        let edge = AudioClip.sampleRate / 5
        var samples: [Float] = [], last = 0
        for phrase in try await engine.speech(in: clip) {
            let start = max(last, phrase.lowerBound - edge), end = min(clip.samples.count, phrase.upperBound + edge)
            guard end > start else { continue }
            samples += clip.samples[start..<end]
            last = end
        }
        return AudioClip(samples: samples)
    }

    public func forget() throws {
        voice?.forget()
        try save()
    }

    /// Labels speakers while the audio arrives, so little is left to do when I stop.
    /// `level` gets the loudness of every piece of audio, in dB. `live` gets a rough idea of
    /// what is said and by whom, with the words only if `words`.
    public func listen(
        to stream: AsyncStream<[Float]>, level: @escaping @Sendable (Float) -> Void = { _ in },
        live: (@Sendable (LiveText.Update) -> Void)? = nil, words: Bool = true
    ) throws {
        guard let voice else { throw ListeningError.notEnrolled }
        let tracker = tracker
        let report = live
        let live = report.map { _ in LiveText(engine: engine, voiceprint: voice.voiceprint, read: words ? read : nil, tracker: tracker) }
        if let live, let report { showing = Task(priority: .utility) { await live.run { report($0) } } }
        listening = Task {
            var clip = AudioClip(samples: [])
            var waiting: [Float] = []
            var busy = 0.0
            let step = AudioClip.sampleRate / 10
            for await samples in stream {
                clip.samples += samples
                await live?.add(samples)
                level(AudioClip(samples: samples).loudness)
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

    /// Who spoke when. Call `settle` after using the answer.
    public func finish() async throws -> Heard {
        guard let listening, let voice else { throw ListeningError.notRecording }
        self.listening = nil
        showing?.cancel()
        let (clip, busy) = try await listening.value
        var mark = ContinuousClock.now
        func lap() -> Double {
            defer { mark = .now }
            return seconds(since: mark)
        }

        let speakers = try await tracker.finish().filter { !$0.ranges.isEmpty }
        let labelling = lap()
        var matches: [SpeakerMatch] = []
        for (index, speaker) in speakers.enumerated() {
            let others = speakers.enumerated().filter { $0.offset != index }.flatMap(\.element.ranges)
            let solo = alone(speaker.ranges, without: others, in: clip)
            let match = solo.duration >= 1
                ? try await cosineSimilarity(voice.voiceprint, engine.voiceprint(of: solo)) : nil
            matches.append(SpeakerMatch(enrolled: speaker.enrolled, match: match))
        }
        let me = pickMe(from: matches)
        var heardSpeakers: [Heard.Speaker] = []
        for (index, (speaker, match)) in zip(speakers, matches).enumerated() {
            var found = Heard.Speaker(
                isMe: me.contains(index), linked: match.enrolled, match: match.match, ranges: speaker.ranges)
            if found.isMe {
                let others = speakers.enumerated().filter { $0.offset != index }.flatMap(\.element.ranges)
                if let stranger = try await takeStranger(out: &found, others: others, in: clip, voice: voice) {
                    heardSpeakers.append(stranger)
                }
            }
            if !found.ranges.isEmpty { heardSpeakers.append(found) }
        }
        let heard = Heard(
            clip: clip,
            speakers: heardSpeakers,
            timings: ["labels_while_talking": busy, "labels_finish": labelling, "voice_check": lap()])
        latest = heard
        return heard
    }

    /// What Parakeet makes of it, for its capitals and punctuation. Its words are less reliable, so never type these.
    public func roughText(of heard: Heard) async throws -> String {
        let all = heard.clip.samples
        var samples = all
        for range in heard.speakers.filter({ !$0.isMe }).flatMap(\.ranges).map({ $0.clamped(to: all.indices) }) {
            samples.replaceSubrange(range, with: repeatElement(0, count: range.count))
        }
        for range in heard.speakers.filter(\.isMe).flatMap(\.ranges).map({ $0.clamped(to: all.indices) }) {
            samples.replaceSubrange(range, with: all[range])
        }
        return try await engine.text(for: AudioClip(samples: samples))
    }

    /// When we take turns, the diarizer can mistake someone else for me. Phrases that do not sound like me become theirs.
    private func takeStranger(
        out me: inout Heard.Speaker, others: [Range<Int>], in clip: AudioClip, voice: LearnedVoice
    ) async throws -> Heard.Speaker? {
        var checked: [(range: Range<Int>, match: Float?)] = []
        for phrase in phrases(of: me.ranges.sorted { $0.lowerBound < $1.lowerBound }) {
            // Two voices at once match badly even when one is mine.
            let solo = alone([phrase], without: others, in: clip)
            let match = solo.duration >= 1 ? try await cosineSimilarity(voice.voiceprint, engine.voiceprint(of: solo)) : nil
            checked.append((phrase, match))
        }
        let mine = pickMine(checked)
        guard mine.contains(false) else { return nil }
        let parts = { (keep: Bool) in zip(checked, mine).filter { $0.1 == keep }.map(\.0) }
        me.ranges = parts(true).map(\.range)
        return Heard.Speaker(
            isMe: false, linked: false, match: parts(false).compactMap(\.match).max(), ranges: parts(false).map(\.range))
    }

    /// Learns from the last dictation and gets ready for the next one. Returns how many pieces it learned.
    public func settle() async throws -> Int {
        var learned = 0
        // Learn only when nobody else is heard. A quiet second voice can hide in pieces labelled as mine alone,
        // and learning from those makes that person match better.
        if let latest, var updated = voice, latest.speakers.count == 1, latest.speakers[0].isMe {
            let solo = alone(latest.speakers[0].ranges, without: [], in: latest.clip)
            for range in chunks(of: [0..<solo.samples.count]) where range.count >= 3 * AudioClip.sampleRate {
                let print = try await engine.voiceprint(of: solo[range])
                if updated.learn(print, match: try cosineSimilarity(updated.voiceprint, print)) { learned += 1 }
            }
            if learned > 0 {
                voice = updated
                try save()
            }
        }
        latest = nil
        try await tracker.begin()
        return learned
    }
}
