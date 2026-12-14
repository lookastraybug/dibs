import FluidAudio
import Foundation
import LockCore

/// FluidAudio's LS-EEND streaming diarizer, enrolled with one voice. Updates every 100 ms.
public actor StreamingSpeakerTracker: SpeakerTracker {
    private let variant: LSEENDVariant
    private let model: LSEENDModel
    private var enrollment: AudioClip?

    /// Downloads the model (about 45 MB) the first time.
    public init(directory: URL, variant: String) async throws {
        guard let match = LSEENDVariant.allCases.first(where: { $0.name == "ls_eend_\(variant)" }) else {
            throw FluidModelsError.unknownVariant(variant)
        }
        self.variant = match
        model = try await LSEENDModel.loadFromHuggingFace(variant: match, cacheDirectory: directory)
    }

    public func enroll(_ clip: AudioClip) { enrollment = clip }

    public func mySpeech(in clip: AudioClip) throws -> [Range<Int>] {
        try speakers(in: clip).filter(\.enrolled).flatMap(\.ranges)
    }

    public struct Speaker: Sendable {
        /// True for the voice LS-EEND linked to the enrollment clip. It can pick the wrong one.
        public var enrolled: Bool
        public var ranges: [Range<Int>]
    }

    private var diarizer: LSEENDDiarizer?
    private var me: Int?
    private var received = 0

    /// Gets ready for a new recording. Takes a few tenths of a second, so call it before I start talking.
    public func begin() throws {
        guard let enrollment else { throw FluidModelsError.notEnrolled }
        var diarizer = try LSEENDDiarizer(model: model)
        let rate = Double(AudioClip.sampleRate)
        let speaker = try diarizer.enrollSpeaker(withAudio: enrollment.samples, sourceSampleRate: rate, named: "me")
        // It hears no speaker at all in some people's enrollment. Then nobody is linked, and the voiceprint decides.
        if speaker == nil { diarizer = try LSEENDDiarizer(model: model) }
        self.diarizer = diarizer
        me = speaker?.index
        received = 0
    }

    /// Adds the next audio, about 100 ms at a time.
    public func add(_ samples: [Float]) throws {
        guard let diarizer else { throw FluidModelsError.notEnrolled }
        received += samples.count
        _ = try diarizer.process(samples: samples, sourceSampleRate: Double(AudioClip.sampleRate))
    }

    /// Everyone heard so far, including what may still change.
    public func soFar() -> [Speaker] {
        guard let diarizer else { return [] }
        let rate = Double(AudioClip.sampleRate)
        return diarizer.timeline.speakers.values.map { speaker in
            let ranges: [Range<Int>] = (speaker.finalizedSegments + speaker.tentativeSegments).compactMap {
                let start = max(0, Int(Double($0.startTime) * rate)), end = Int(Double($0.endTime) * rate)
                return end > start ? start..<end : nil
            }
            return Speaker(enrolled: speaker.index == me, ranges: ranges)
        }
    }

    /// Everyone who spoke since `begin`. Their ranges can overlap.
    public func finish() throws -> [Speaker] {
        guard let diarizer else { throw FluidModelsError.notEnrolled }
        defer { self.diarizer = nil }
        _ = try diarizer.finalizeSession()
        let rate = Double(AudioClip.sampleRate)
        return diarizer.timeline.speakers.values.map { speaker in
            let ranges: [Range<Int>] = speaker.finalizedSegments.compactMap {
                let start = max(0, Int(Double($0.startTime) * rate))
                let end = min(received, Int(Double($0.endTime) * rate))
                return end > start ? start..<end : nil
            }
            return Speaker(enrolled: speaker.index == me, ranges: ranges)
        }
    }

    /// Everyone who speaks in the clip, fed in small steps the way a microphone would.
    public func speakers(in clip: AudioClip) throws -> [Speaker] {
        try begin()
        let step = AudioClip.sampleRate / 10
        for start in stride(from: 0, to: clip.samples.count, by: step) {
            try add(Array(clip.samples[start..<min(start + step, clip.samples.count)]))
        }
        return try finish()
    }
}
