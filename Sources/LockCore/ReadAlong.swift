/// Follows someone reading a script aloud, from the words recognized so far.
public struct ReadAlong: Sendable {
    /// The script, split at spaces.
    public let words: [String]
    /// How many of them have been read.
    public private(set) var read = 0
    /// Seconds of speech with words in it.
    public private(set) var speech = 0.0
    public private(set) var isDone = false

    /// This much speech is plenty. 10 s did as well as 60 s in the tests, and the extra leaves room for a bad start.
    public static let enough = 15.0
    private static let least = 8.0
    private static let most = 25.0

    public init(script: String) { words = script.split(separator: " ").map(String.init) }

    /// From 0 to 1. Pauses do not move it.
    public var progress: Double { isDone ? 1 : min(speech / Self.enough, 0.95) }

    /// `text` is everything heard so far. `quiet` is how long ago the last word ended.
    public mutating func hear(_ text: String, speech: Double, quiet: Double) {
        self.speech = max(self.speech, speech)
        let heard = text.split(separator: " ").map(plain).filter { !$0.isEmpty }
        let script = words.map(plain)
        var position = 0, index = 0
        while index < heard.count {
            let word = heard[index]
            // A word can be missed or misheard, so look a little ahead.
            if let found = (position..<min(position + 4, script.count)).first(where: { alike(script[$0], word) }) {
                position = found + 1
            } else if index + 1 < heard.count, position + 4 < script.count - 1,
                // Someone who started late, or skipped a line, is followed to where they are. Two words in a row say so.
                let found = (position + 4..<script.count - 1).first(where: {
                    alike(script[$0], word) && alike(script[$0 + 1], heard[index + 1]) && word.count + heard[index + 1].count >= 6
                }) {
                position = found + 2
                index += 1
            }
            index += 1
        }
        // Later text can revise earlier words, but a lit word never goes dark again.
        read = max(read, position)
        // The last word or two are the easiest to mishear.
        let finished = read >= words.count - 1 && self.speech >= Self.least
        // Someone who says something else gives just as good a recording. Wait for a pause, not mid-sentence.
        isDone = isDone || finished || (self.speech >= Self.enough && quiet >= 1.5) || self.speech >= Self.most
    }
}

private func plain(_ word: some StringProtocol) -> String { word.lowercased().filter { $0.isLetter || $0.isNumber } }

/// The same word, give or take one letter in longer ones.
private func alike(_ a: String, _ b: String) -> Bool {
    if a == b { return true }
    guard min(a.count, b.count) >= 4, abs(a.count - b.count) <= 1 else { return false }
    let start = zip(a, b).prefix { $0 == $1 }.count
    let end = zip(a.reversed(), b.reversed()).prefix { $0 == $1 }.count
    return start + end >= max(a.count, b.count) - 1
}
