import Foundation
@testable import LockCore
import StreamingDiarization
import Testing
import VoiceprintGate

private func tone(_ seconds: Double, level: Float) -> AudioClip {
    AudioClip(samples: (0..<Int(seconds * 16_000)).map { level * sin(Float($0) * 0.17) })
}

@Test func mixPlacesOtherSpeakerAtTheRequestedOverlapAndLevel() throws {
    let me = AudioClip(samples: .init(repeating: 0.1, count: 1000))
    let other = AudioClip(samples: .init(repeating: 0.4, count: 1000))
    let mixed = try mix(me: me, other: other, overlap: 0.25, otherLevel: -20)
    #expect(mixed.samples.count == 1750)
    #expect(abs(mixed.samples[749] - 0.1) < 1e-5)
    #expect(abs(mixed.samples[750] - 0.11) < 1e-5)
    #expect(abs(mixed.samples[1749] - 0.01) < 1e-5)
}

@Test func mixRejectsBadInput() {
    #expect(throws: AudioError.self) {
        try mix(me: tone(1, level: 0.1), other: tone(1, level: 0.1), overlap: 1.5, otherLevel: 0)
    }
    #expect(throws: AudioError.self) {
        try mix(me: tone(1, level: 0.1), other: AudioClip(samples: [0, 0]), overlap: 1, otherLevel: 0)
    }
}

@Test func wavRoundTripKeepsLengthAndLevel() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).wav")
    defer { try? FileManager.default.removeItem(at: url) }
    let original = tone(1.5, level: 0.5)
    try original.write(to: url)
    let loaded = try AudioClip(contentsOf: url)
    #expect(loaded.samples.count == original.samples.count)
    #expect(abs(loaded.rms - original.rms) < 0.001)
}

@Test func chunksCoverSpeechWithoutOverlap() {
    #expect(chunks(of: [0..<100_000, 120_000..<130_000]) == [0..<50_000, 50_000..<100_000, 120_000..<130_000])
}

@Test func scoringSeparatesMistakesFromLeaks() {
    let mine = "the copper kettle rattled"
    let other = "seven pilots landed early"
    #expect(score(output: "The copper kettle rattled.", mine: mine, other: other)
        == Score(ownErrors: 0, ownWords: 4, leakedWords: 0, otherWords: 4))
    #expect(score(output: "the copper seven pilots kettle rattled", mine: mine, other: other)
        == Score(ownErrors: 2, ownWords: 4, leakedWords: 2, otherWords: 4))
    #expect(score(output: "the copper cattle rattled", mine: mine, other: other)
        == Score(ownErrors: 1, ownWords: 4, leakedWords: 0, otherWords: 4))
    #expect(score(output: "", mine: mine, other: other).ownErrors == 4)
}

// Fakes: the voice is encoded in the sign of the samples.
private struct FakeModels: SpeechDetector, VoiceprintModel, Transcriber {
    func speech(in clip: AudioClip) async throws -> [Range<Int>] { [0..<clip.samples.count] }
    func voiceprint(of clip: AudioClip) async throws -> [Float] { clip.samples[0] > 0 ? [1, 0] : [0, 1] }
    func text(for clip: AudioClip) async throws -> String { clip.samples[0] > 0 ? "me" : "them" }
}

@Test func gateTypesOnlyMatchingChunks() async throws {
    let fake = FakeModels()
    let gate = VoiceprintGate(detector: fake, model: fake, transcriber: fake, threshold: 0.5, chunkSeconds: 1)
    let me = AudioClip(samples: .init(repeating: 0.1, count: 16_000))
    let them = AudioClip(samples: .init(repeating: -0.1, count: 16_000))
    await #expect(throws: GateError.self) { try await gate.transcribe(me) }
    try await gate.enroll(me)
    let result = try await gate.transcribe(AudioClip(samples: me.samples + them.samples + me.samples))
    #expect(result.text == "me me")
    #expect(result.chunks.map(\.kept) == [true, false, true])
    #expect(result.chunks[1].timings["transcription"] == nil)
}

@Test func aloneLeavesOutOverlapAndSilence() {
    let clip = AudioClip(samples: [1, 2, 3, 4, 5, 6])
    #expect(alone([0..<4], without: [2..<3, 5..<6], in: clip).samples == [1, 2, 4])
}

@Test func joinedPadsMergesAndDropsShortRegions() {
    let regions = joined(
        [0..<16_000, 20_000..<32_000, 60_000..<61_000], length: 70_000, padding: 0.1, gap: 0.4, shortest: 0.5)
    #expect(regions == [0..<33_600])
}

@Test func pickMeUsesBothClues() {
    func speaker(_ linked: Bool, _ match: Float?) -> SpeakerMatch { SpeakerMatch(enrolled: linked, match: match) }
    #expect(pickMe(from: [speaker(false, 0.2), speaker(true, 0.55)]) == [1])
    #expect(pickMe(from: [speaker(true, nil), speaker(false, 0.4)]) == [0])
    #expect(pickMe(from: [speaker(true, 0.1), speaker(false, 0.7)]) == [1])
    #expect(pickMe(from: [speaker(false, 0.5)]) == [])
    // Someone else alone, as measured on a real recording.
    #expect(pickMe(from: [speaker(true, 0.41)]) == [])
    #expect(pickMe(from: []) == [])
}

@Test func learnedVoiceOnlyLearnsWhenSureAndCanForget() {
    var voice = LearnedVoice(enrollment: [2, 0])
    #expect(voice.voiceprint == [1, 0])
    let unsure = voice.learn([0, 1], match: 0.59)
    #expect(!unsure)
    #expect(voice.voiceprint == [1, 0])
    let sure = voice.learn([0, 5], match: 0.6)
    #expect(sure)
    // The enrollment weighs four times as much as one piece.
    #expect(abs(voice.voiceprint[0] / voice.voiceprint[1] - 4) < 0.001)
    #expect(voice.pieces == 1)
    voice.forget()
    #expect(voice.voiceprint == [1, 0] && voice.pieces == 0)
}
