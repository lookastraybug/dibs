import LockCore
import Testing

private func seconds(_ start: Double, _ end: Double) -> Range<Int> { Int(start * 16_000)..<Int(end * 16_000) }

@Test func phrasesEndAtPausesAndAfterAFewSeconds() {
    #expect(phrases(of: [seconds(0, 1), seconds(1.1, 2), seconds(2.5, 3)]) == [seconds(0, 2), seconds(2.5, 3)])
    #expect(phrases(of: [seconds(0, 6)]) == [seconds(0, 3), seconds(3, 6)])
}

@Test func aShortPhraseGoesWithItsNeighbor() {
    let picked = pickMine([
        (seconds(0, 3), 0.7), (seconds(3.3, 3.8), nil), (seconds(6, 9), 0.1), (seconds(9.3, 9.6), nil), (seconds(12, 14), 0.5),
    ])
    #expect(picked == [true, true, false, false, true])
    #expect(pickMine([(seconds(0, 0.5), nil)]) == [true])
}
