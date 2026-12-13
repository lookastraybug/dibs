import LockCore

/// Direction B. Follows who is speaking over time and transcribes only the parts where I speak.
public actor StreamingDiarization: Direction {
    public nonisolated let name = "streaming-diarization"
    private let tracker: any SpeakerTracker
    private let transcriber: any Transcriber
    private let chunkSeconds: Double

    public init(tracker: any SpeakerTracker, transcriber: any Transcriber, chunkSeconds: Double = 5) {
        self.tracker = tracker
        self.transcriber = transcriber
        self.chunkSeconds = chunkSeconds
    }

    public func enroll(_ clip: AudioClip) async throws { try await tracker.enroll(clip) }

    public func transcribe(_ clip: AudioClip) async throws -> DirectionResult {
        let clock = ContinuousClock()
        var mark = clock.now
        func lap() -> Double {
            let now = clock.now
            defer { mark = now }
            return (now - mark) / .seconds(1)
        }

        let mine = joined(try await tracker.mySpeech(in: clip), length: clip.samples.count)
        let tracking = lap()
        var reports: [ChunkReport] = []
        for range in chunks(of: mine, seconds: chunkSeconds) {
            let piece = clip[range]
            _ = lap()
            let text = try await transcriber.text(for: piece)
            var timings = ["transcription": lap()]
            // Tracking covers the whole clip, so it is reported once, on the first chunk.
            if reports.isEmpty { timings["tracking"] = tracking }
            reports.append(
                ChunkReport(
                    start: Double(range.lowerBound) / Double(AudioClip.sampleRate), duration: piece.duration,
                    loudness: piece.loudness, similarity: nil, kept: true, text: text, timings: timings))
        }
        return DirectionResult(text: reports.map(\.text).filter { !$0.isEmpty }.joined(separator: " "), chunks: reports)
    }
}

/// Pads each region, joins regions with short gaps, then drops very short ones.
public func joined(
    _ regions: [Range<Int>], length: Int, padding: Double = 0.15, gap: Double = 0.4, shortest: Double = 0.5
) -> [Range<Int>] {
    let rate = Double(AudioClip.sampleRate)
    let pad = Int(padding * rate)
    var result: [Range<Int>] = []
    for region in regions.sorted(by: { $0.lowerBound < $1.lowerBound }) {
        let padded = max(0, region.lowerBound - pad)..<max(min(length, region.upperBound + pad), 0)
        if let last = result.last, padded.lowerBound - last.upperBound <= Int(gap * rate) {
            result[result.count - 1] = last.lowerBound..<max(last.upperBound, padded.upperBound)
        } else {
            result.append(padded)
        }
    }
    return result.filter { $0.count >= Int(shortest * rate) }
}
