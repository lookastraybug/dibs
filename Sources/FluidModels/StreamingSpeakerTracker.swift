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

    /// Everyone who speaks in the clip. Their ranges can overlap.
    public func speakers(in clip: AudioClip) throws -> [Speaker] {
        guard let enrollment else { throw FluidModelsError.notEnrolled }
        var diarizer = try LSEENDDiarizer(model: model)
        let rate = Double(AudioClip.sampleRate)
        let me = try diarizer.enrollSpeaker(withAudio: enrollment.samples, sourceSampleRate: rate, named: "me")
        // It hears no speaker at all in some people's enrollment. Then nobody is linked, and the voiceprint decides.
        if me == nil { diarizer = try LSEENDDiarizer(model: model) }
        // Feed the clip after the enrollment in small steps, the way a microphone would.
        let step = AudioClip.sampleRate / 10
        for start in stride(from: 0, to: clip.samples.count, by: step) {
            let end = min(start + step, clip.samples.count)
            _ = try diarizer.process(samples: Array(clip.samples[start..<end]), sourceSampleRate: rate)
        }
        _ = try diarizer.finalizeSession()
        return diarizer.timeline.speakers.values.map { speaker in
            let ranges: [Range<Int>] = speaker.finalizedSegments.compactMap {
                let start = max(0, Int(Double($0.startTime) * rate))
                let end = min(clip.samples.count, Int(Double($0.endTime) * rate))
                return end > start ? start..<end : nil
            }
            return Speaker(enrolled: speaker.index == me?.index, ranges: ranges)
        }
    }
}
