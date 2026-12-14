import FluidModels
import Foundation
import LockCore
import VoiceprintGate

/// Turns one phrase into text, given who speaks in it.
public typealias Reader = @Sendable (AudioClip, [(isMe: Bool, range: Range<Int>)]) async throws -> String

/// Rough text while someone is still talking. `read` gets one phrase at a time, and phrases that do not sound like me
/// are left out. Two people at once can still mix, so this is for showing, never for typing.
public actor LiveText {
    public struct Update: Sendable {
        public var text = ""
        /// The part that can be typed already: phrases that match my voice, with nobody else in them.
        public var sureText = ""
        /// How long this took to work out, in seconds.
        public var took = 0.0
        /// Whoever talks right now is clearly not me.
        public var isSomeoneElse = false
        /// Seconds of speech with words in it.
        var speech = 0.0
        /// How long ago the last word ended.
        var quiet = 0.0
    }

    private let engine: FluidModels
    private let voiceprint: [Float]?
    private let read: Reader?
    /// Audio that is not part of a finished phrase yet.
    private var waiting: [Float] = []
    private var added = 0
    private var dropped = 0
    private let tracker: StreamingSpeakerTracker?
    private var finished = Update()
    private var lastWasMe = false

    /// Without a voiceprint everyone's words are shown.
    init(engine: FluidModels, voiceprint: [Float]?, read: Reader?, tracker: StreamingSpeakerTracker? = nil) {
        self.tracker = tracker
        self.engine = engine
        self.voiceprint = voiceprint
        self.read = read
    }

    func add(_ samples: [Float]) {
        waiting += samples
        added += samples.count
    }

    /// Reports about twice a second until cancelled.
    func run(_ report: @Sendable (Update) async -> Void) async {
        var seen = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, added > seen else { continue }
            seen = added
            let start = ContinuousClock.now
            if var update = try? await update(), !Task.isCancelled {
                update.took = (ContinuousClock.now - start) / .seconds(1)
                await report(update)
            }
        }
    }

    func update() async throws -> Update {
        let clip = AudioClip(samples: waiting)
        let rate = Double(AudioClip.sampleRate)
        guard clip.duration >= 0.5 else { return finished }
        let phrases = try await engine.speech(in: clip)
        var shown = finished
        shown.quiet = (clip.duration - Double(phrases.last?.upperBound ?? 0) / rate)
        var used = phrases.isEmpty ? max(0, clip.samples.count - AudioClip.sampleRate / 2) : 0
        for phrase in phrases {
            let part = clip[phrase]
            let match = try await match(part)
            let isMe = match.map { $0 >= 0.5 } ?? lastWasMe
            shown.isSomeoneElse = part.duration >= 1.5 && shown.quiet < 1 && (match ?? 1) < 0.35
            let voices = await voices(in: phrase)
            let text = isMe ? try await read?(part, who(in: voices, phrase)) ?? "" : ""
            if !text.isEmpty {
                shown.text += (shown.text.isEmpty ? "" : " ") + text
                shown.speech += part.duration
                if let match, match >= 0.5, voices.count < 2 { shown.sureText += (shown.sureText.isEmpty ? "" : " ") + text }
            }
            // Half a second of quiet ends a phrase. It is never looked at again.
            if clip.samples.count - phrase.upperBound > AudioClip.sampleRate / 2 {
                finished.text = shown.text
                finished.sureText = shown.sureText
                finished.speech = shown.speech
                lastWasMe = isMe
                used = phrase.upperBound
            }
        }
        dropped += used
        waiting.removeFirst(used)
        return shown
    }

    /// Who the tracker hears in a phrase, for more than a moment.
    private func voices(in phrase: Range<Int>) async -> [(isMe: Bool, ranges: [Range<Int>])] {
        let start = phrase.lowerBound + dropped, whole = 0..<phrase.count
        return await (tracker?.soFar() ?? []).map { speaker in
            (isMe: speaker.enrolled, ranges: speaker.ranges.map { ($0.lowerBound - start)..<($0.upperBound - start) }
                .filter { $0.overlaps(whole) }.map { $0.clamped(to: whole) })
        }.filter { $0.ranges.reduce(0) { $0 + $1.count } > AudioClip.sampleRate / 5 }
    }

    /// Everything is mine when the tracker knows nothing about me here.
    private func who(in voices: [(isMe: Bool, ranges: [Range<Int>])], _ phrase: Range<Int>) -> [(isMe: Bool, range: Range<Int>)] {
        let parts = voices.flatMap { voice in voice.ranges.map { (isMe: voice.isMe, range: $0) } }
        return parts.contains(where: \.isMe) ? parts : [(isMe: true, range: 0..<phrase.count)]
    }

    /// How much a phrase sounds like me, or nil if it is too short to tell.
    private func match(_ phrase: AudioClip) async throws -> Float? {
        guard let voiceprint else { return 1 }
        guard phrase.duration >= 1 else { return nil }
        return try await cosineSimilarity(voiceprint, engine.voiceprint(of: phrase))
    }
}
