import FluidModels
import Foundation
import LockCore
import StreamingDiarization
import VoiceprintGate

let usage = """
    lockbench setup
    lockbench run <my-enrollment.wav> <clip.wav> <threshold> <output.txt>
    lockbench track <my-enrollment.wav> <clip.wav> <ami|ch|dih2|dih3> <output.txt>
    lockbench labels <my-enrollment.wav> <clip.wav> <ami|ch|dih2|dih3>
    lockbench text <clip.wav>...
    lockbench voiceprints <list-of-wavs.txt>
    lockbench mix <me.wav> <other.wav> <overlap 0-1> <other level dB> <out.wav>
    lockbench score <output.txt> <my-script.txt> <other-script.txt>
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func clip(_ path: String) throws -> AudioClip { try AudioClip(contentsOf: URL(fileURLWithPath: path)) }
func text(_ path: String) throws -> String { try String(contentsOfFile: path, encoding: .utf8) }

let models = URL(fileURLWithPath: "models", isDirectory: true)

/// Highest memory this process has used, in MB.
func peakMemory() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    return Double(usage.ru_maxrss) / 1_048_576
}

func report(_ direction: any Direction, on input: AudioClip, warmUp enrollment: AudioClip, output: String) async throws {
    // The first run of each model is slower, so warm up before timing.
    let clock = ContinuousClock()
    _ = try await direction.transcribe(enrollment)

    let start = clock.now
    let result = try await direction.transcribe(input)
    let seconds = (clock.now - start) / .seconds(1)
    for chunk in result.chunks {
        let timings = chunk.timings.sorted { $0.key < $1.key }
            .map { String(format: "%@ %.0f ms", $0.key, $0.value * 1000) }.joined(separator: ", ")
        print(String(
            format: "%6.2f s  %.2f s  %.1f dBFS  match %.3f  %@  [%@]  %@", chunk.start, chunk.duration,
            chunk.loudness, chunk.similarity ?? .nan, chunk.kept ? "keep" : "drop", timings, chunk.text))
    }
    print(String(
        format: "processing %.2f s for %.2f s of audio, real-time factor %.3f, peak memory %.0f MB",
        seconds, input.duration, seconds / input.duration, peakMemory()))
    try result.text.write(toFile: output, atomically: true, encoding: .utf8)
}

let arguments = Array(CommandLine.arguments.dropFirst())
do {
    switch (arguments.first, arguments.count) {
    case ("setup", 1):
        try FileManager.default.createDirectory(at: models, withIntermediateDirectories: true)
        _ = try await FluidModels(directory: models, download: true)
        print("ready")
    case ("run", 5):
        guard let threshold = Float(arguments[3]) else { fail(usage) }
        if FileManager.default.fileExists(atPath: arguments[4]) { fail("\(arguments[4]) already exists") }
        let enrollment = try clip(arguments[1])
        let input = try clip(arguments[2])
        let engine = try await FluidModels(directory: models)
        let gate = VoiceprintGate(detector: engine, model: engine, transcriber: engine, threshold: threshold)
        try await gate.enroll(enrollment)
        _ = try await engine.text(for: enrollment)
        try await report(gate, on: input, warmUp: enrollment, output: arguments[4])
    case ("track", 5):
        if FileManager.default.fileExists(atPath: arguments[4]) { fail("\(arguments[4]) already exists") }
        let enrollment = try clip(arguments[1])
        let engine = try await FluidModels(directory: models)
        let tracker = try await StreamingSpeakerTracker(directory: models, variant: arguments[3])
        let direction = StreamingDiarization(tracker: tracker, transcriber: engine)
        try await direction.enroll(enrollment)
        try await report(direction, on: clip(arguments[2]), warmUp: enrollment, output: arguments[4])
    case ("labels", 4):
        let (enrollment, input) = (try clip(arguments[1]), try clip(arguments[2]))
        let tracker = try await StreamingSpeakerTracker(directory: models, variant: arguments[3])
        await tracker.enroll(enrollment)
        let engine = try await FluidModels(directory: models)
        let mine = try await averageVoiceprint(of: enrollment, with: engine)
        let clock = ContinuousClock()
        let start = clock.now
        let speakers = try await tracker.speakers(in: input).filter { !$0.ranges.isEmpty }
        let tracked = clock.now
        // LS-EEND says who speaks when. The voiceprint decides which of them is me.
        var matches: [SpeakerMatch] = []
        for (index, speaker) in speakers.enumerated() {
            let others = speakers.enumerated().filter { $0.offset != index }.flatMap(\.element.ranges)
            let solo = alone(speaker.ranges, without: others, in: input)
            let match = solo.duration >= 1 ? try await cosineSimilarity(mine, engine.voiceprint(of: solo)) : nil
            matches.append(SpeakerMatch(enrolled: speaker.enrolled, match: match))
        }
        let me = pickMe(from: matches)
        // Details go to stderr so the labels stay easy to read by other tools.
        var details = String(format: "labels %.3f s, voice check %.3f s", (tracked - start) / .seconds(1), (clock.now - tracked) / .seconds(1))
        for (index, speaker) in speakers.enumerated() {
            details += String(format: "\n%@ match %.3f%@", me.contains(index) ? "me" : "other",
                matches[index].match ?? .nan, speaker.enrolled ? ", linked to enrollment" : "")
            details += ", speaks " + speaker.ranges.map {
                String(format: "%.1f-%.1f", Double($0.lowerBound) / 16_000, Double($0.upperBound) / 16_000)
            }.joined(separator: " ")
        }
        FileHandle.standardError.write(Data((details + "\n").utf8))
        for (index, speaker) in speakers.enumerated() {
            for range in speaker.ranges {
                print(String(format: "%@ %.3f %.3f", me.contains(index) ? "me" : "other",
                    Double(range.lowerBound) / 16_000, Double(range.upperBound) / 16_000))
            }
        }
    case ("text", 2...):
        // Parakeet on whole clips, with its capitals and punctuation.
        let engine = try await FluidModels(directory: models)
        _ = try await engine.text(for: clip(arguments[1]))
        for path in arguments.dropFirst() {
            let clock = ContinuousClock(), input = try clip(path), start = clock.now
            let text = try await engine.text(for: input)
            print(String(format: "%.3f s\t%@", (clock.now - start) / .seconds(1), text))
        }
    case ("voiceprints", 2):
        // One line of numbers per file, for trying voiceprint rules outside the app.
        let engine = try await FluidModels(directory: models)
        for path in try text(arguments[1]).split(separator: "\n") {
            let values = try await averageVoiceprint(of: clip(String(path)), with: engine)
            print(values.map { String($0) }.joined(separator: " "))
        }
    case ("mix", 6):
        guard let overlap = Double(arguments[3]), let level = Float(arguments[4]) else { fail(usage) }
        let out = URL(fileURLWithPath: arguments[5])
        if FileManager.default.fileExists(atPath: out.path) { fail("\(out.path) already exists") }
        let mixed = try mix(me: clip(arguments[1]), other: clip(arguments[2]), overlap: overlap, otherLevel: level)
        try mixed.write(to: out)
        print(String(format: "%.2f s  %.1f dBFS  %@", mixed.duration, mixed.loudness, out.path))
    case ("score", 4):
        let result = try score(output: text(arguments[1]), mine: text(arguments[2]), other: text(arguments[3]))
        print(String(format: "own WER %.1f%% (%d/%d)", result.wordErrorRate * 100, result.ownErrors, result.ownWords))
        print(String(format: "leak %.1f%% (%d/%d)", result.leakRate * 100, result.leakedWords, result.otherWords))
    default:
        fail(usage)
    }
} catch {
    fail("\(error)")
}
