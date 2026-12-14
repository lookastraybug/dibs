import FluidModels
import Foundation
import LockCore
import VoiceprintGate

/// Rough text while someone is still talking. Parakeet reads one phrase at a time, and phrases that do not sound like me
/// are left out. Two people at once can still mix, so this is for showing, never for typing.
public actor LiveText {
    public struct Update: Sendable {
        public var text = ""
        /// Whoever talks right now is clearly not me.
        public var isSomeoneElse = false
        /// Seconds of speech with words in it.
        var speech = 0.0
        /// How long ago the last word ended.
        var quiet = 0.0
    }

    private let engine: FluidModels
    private let voiceprint: [Float]?
    private let words: Bool
    /// Audio that is not part of a finished phrase yet.
    private var waiting: [Float] = []
    private var added = 0
    private var finished = Update()
    private var lastWasMe = false

    /// Without a voiceprint everyone's words are shown.
    init(engine: FluidModels, voiceprint: [Float]?, words: Bool = true) {
        self.engine = engine
        self.voiceprint = voiceprint
        self.words = words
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
            if let update = try? await update(), !Task.isCancelled { await report(update) }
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
            let text = isMe && words ? try await engine.text(for: part) : ""
            if !text.isEmpty {
                shown.text += (shown.text.isEmpty ? "" : " ") + text
                shown.speech += part.duration
            }
            // Half a second of quiet ends a phrase. It is never looked at again.
            if clip.samples.count - phrase.upperBound > AudioClip.sampleRate / 2 {
                finished.text = shown.text
                finished.speech = shown.speech
                lastWasMe = isMe
                used = phrase.upperBound
            }
        }
        waiting.removeFirst(used)
        return shown
    }

    /// How much a phrase sounds like me, or nil if it is too short to tell.
    private func match(_ phrase: AudioClip) async throws -> Float? {
        guard let voiceprint else { return 1 }
        guard phrase.duration >= 1 else { return nil }
        return try await cosineSimilarity(voiceprint, engine.voiceprint(of: phrase))
    }
}
