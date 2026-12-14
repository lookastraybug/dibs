import LockCore
import Testing

private let script = "Look at the login page and find out why the button stays disabled."

@Test func wordsLightUpAsTheyAreRead() {
    var reading = ReadAlong(script: script)
    reading.hear("look at the", speech: 1, quiet: 0)
    #expect(reading.read == 3)
    reading.hear("Look at the log in page and", speech: 2, quiet: 0)
    #expect(reading.read == 6)
    reading.hear("look", speech: 2, quiet: 0)  // A revision never unlights a word.
    #expect(reading.read == 6 && !reading.isDone)
}

@Test func aFastReaderIsDoneAtTheEnd() {
    var reading = ReadAlong(script: script)
    reading.hear(script, speech: 5, quiet: 0)
    #expect(!reading.isDone)
    reading.hear(script, speech: 8, quiet: 0)
    #expect(reading.isDone && reading.progress == 1)
}

@Test func otherWordsCountAsSpeechAndEndAtAPause() {
    var reading = ReadAlong(script: script)
    reading.hear("something completely different", speech: 16, quiet: 0.2)
    #expect(!reading.isDone && reading.progress < 1)
    reading.hear("something completely different", speech: 16, quiet: 2)
    #expect(reading.isDone)
}
