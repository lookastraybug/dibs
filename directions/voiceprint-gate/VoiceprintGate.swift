import LockCore

public enum GateError: Error {
    case notEnrolled
    case voiceprintMismatch
}

/// Direction A. Transcribes a chunk only when its voice matches the enrolled one.
public actor VoiceprintGate: Direction {
    public nonisolated let name = "voiceprint-gate"
    private let detector: any SpeechDetector
    private let model: any VoiceprintModel
    private let transcriber: any Transcriber
    private let threshold: Float
    private let chunkSeconds: Double
    private var enrolled: [Float]?

    /// `threshold` has no default because it has to come from measurements.
    public init(
        detector: any SpeechDetector, model: any VoiceprintModel, transcriber: any Transcriber,
        threshold: Float, chunkSeconds: Double = 5
    ) {
        self.detector = detector
        self.model = model
        self.transcriber = transcriber
        self.threshold = threshold
        self.chunkSeconds = chunkSeconds
    }

    public func enroll(_ clip: AudioClip) async throws {
        enrolled = try await averageVoiceprint(of: clip, with: model)
    }

    public func transcribe(_ clip: AudioClip) async throws -> DirectionResult {
        guard let enrolled else { throw GateError.notEnrolled }
        let clock = ContinuousClock()
        var mark = clock.now
        func lap() -> Double {
            let now = clock.now
            defer { mark = now }
            return (now - mark) / .seconds(1)
        }

        let speech = try await detector.speech(in: clip)
        let detection = lap()
        var reports: [ChunkReport] = []
        for range in chunks(of: speech, seconds: chunkSeconds) {
            let piece = clip[range]
            _ = lap()
            let print = try await model.voiceprint(of: piece)
            let similarity = try cosineSimilarity(enrolled, print)
            var timings = ["voiceprint": lap()]
            // Detection covers the whole clip, so it is reported once, on the first chunk.
            if reports.isEmpty { timings["detection"] = detection }
            let kept = similarity >= threshold
            var text = ""
            if kept {
                text = try await transcriber.text(for: piece)
                timings["transcription"] = lap()
            }
            reports.append(
                ChunkReport(
                    start: Double(range.lowerBound) / Double(AudioClip.sampleRate), duration: piece.duration,
                    loudness: piece.loudness, similarity: similarity, kept: kept, text: text, timings: timings))
        }
        let text = reports.map(\.text).filter { !$0.isEmpty }.joined(separator: " ")
        return DirectionResult(text: text, chunks: reports)
    }
}

public func cosineSimilarity(_ left: [Float], _ right: [Float]) throws -> Float {
    guard left.count == right.count, !left.isEmpty else { throw GateError.voiceprintMismatch }
    var dot: Float = 0
    var leftEnergy: Float = 0
    var rightEnergy: Float = 0
    for (a, b) in zip(left, right) {
        dot += a * b
        leftEnergy += a * a
        rightEnergy += b * b
    }
    let scale = (leftEnergy * rightEnergy).squareRoot()
    return scale > 0 ? dot / scale : 0
}
