/// A voiceprint from a longer clip: the average over equal pieces of up to `seconds`.
/// The model looks at no more than 10 s at a time, so anything longer would otherwise be ignored.
public func averageVoiceprint(
    of clip: AudioClip, with model: any VoiceprintModel, seconds: Double = 10
) async throws -> [Float] {
    var total: [Float] = []
    for range in chunks(of: [0..<clip.samples.count], seconds: seconds) {
        let print = try await model.voiceprint(of: clip[range])
        let length = print.reduce(0) { $0 + $1 * $1 }.squareRoot()
        guard length > 0 else { continue }
        if total.isEmpty { total = .init(repeating: 0, count: print.count) }
        for index in total.indices { total[index] += print[index] / length }
    }
    return total
}

public struct SpeakerMatch: Sendable {
    /// Linked to the enrollment clip by the diarizer.
    public var enrolled: Bool
    /// Voiceprint match, or nil when they barely speak alone.
    public var match: Float?

    public init(enrolled: Bool, match: Float?) {
        self.enrolled = enrolled
        self.match = match
    }
}

/// Which speakers are me, from two clues: the diarizer's link to the enrollment, and the voiceprint match.
/// The linked speaker needs only a fair match, or none when there is too little audio to check it.
/// Anyone else has to be the best match and a strong one.
public func pickMe(from speakers: [SpeakerMatch], linked: Float = 0.4, unlinked: Float = 0.6) -> Set<Int> {
    var picked = Set(speakers.indices.filter { speakers[$0].enrolled && speakers[$0].match ?? linked >= linked })
    let best = speakers.indices.filter { speakers[$0].match != nil }.max { speakers[$0].match! < speakers[$1].match! }
    if let best, speakers[best].match! >= unlinked { picked.insert(best) }
    return picked
}
