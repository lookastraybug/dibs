import Foundation
import MLX

/// Who speaks when, in seconds.
public struct Speech: Sendable {
    public var isMe: Bool
    public var start: Double
    public var end: Double

    public init(isMe: Bool, start: Double, end: Double) {
        self.isMe = isMe
        self.start = start
        self.end = end
    }
}

/// Types what I say, also while someone else talks. Runs DiCoW on the GPU with MLX.
public actor Recognizer {
    private let network: Network
    private let filters: MLXArray
    private let words: [Data?]

    /// `folder` holds what `convert` writes.
    public init(folder: URL) throws {
        var weights = try loadArrays(url: folder.appending(path: "model.safetensors"))
        guard let filters = weights.removeValue(forKey: "mel_filters") else { throw CocoaError(.fileReadCorruptFile) }
        self.filters = filters
        network = Network(weights: weights)
        eval(Array(weights.values), filters)
        Memory.cacheLimit = 256 << 20  // Otherwise it holds on to several times what the next dictation needs.
        words = try Self.readWords(folder.appending(path: "vocab.json"))
    }

    /// The most GPU memory used so far, in GB.
    public static var memory: Double { (Double(Memory.peakMemory) / 1e8).rounded() / 10 }

    /// The first run is slow, so do it before it matters.
    public func warmUp() {
        _ = text(of: [Float](repeating: 0, count: 16_000), speakers: [Speech(isMe: true, start: 0, end: 1)])
    }

    /// `samples` is 16 kHz mono.
    public func text(of samples: [Float], speakers: [Speech]) -> String {
        guard speakers.contains(where: \.isMe) else { return "" }
        let padded = samples + [Float](repeating: 0, count: max(0, 30 * 16_000 - samples.count))
        let picture = mel(padded, filters: filters).asType(.float16)
        let moments = Self.moments(speakers, count: picture.dim(0) / 2)

        var tokens: [Int] = [], position = 0
        while position < picture.dim(0) {
            let available = min(picture.dim(0) - position, Size.frames)
            let window = padding(picture[position..<(position + available)], to: Size.frames)
            // After the end of the clip there is silence.
            var now = Array(moments[(position / 2)..<min(position / 2 + available / 2, moments.count)])
            now += [[Float16]](repeating: [1, 0, 0, 0], count: Size.steps - now.count)
            let encoded = network.encode(
                window.expandedDimensions(axis: 0), speakers: MLXArray(now.flatMap { $0 }, [Size.steps, 4]))
            let found = split(generate(encoded), available: available)
            tokens += found.tokens
            position += found.advance
        }
        return spell(tokens)
    }

    private func padding(_ x: MLXArray, to count: Int) -> MLXArray {
        x.dim(0) == count ? x : concatenated([x, MLXArray.zeros([count - x.dim(0), x.dim(1)], dtype: x.dtype)])
    }

    /// Silence, only me, only others, or both, 50 times a second.
    static func moments(_ speakers: [Speech], count: Int) -> [[Float16]] {
        var me = [Bool](repeating: false, count: count), others = me
        for part in speakers {
            let range = Int((part.start * 50).rounded(.toNearestOrEven))..<max(
                Int((part.start * 50).rounded(.toNearestOrEven)), Int((part.end * 50).rounded(.toNearestOrEven)))
            for index in range.clamped(to: 0..<count) {
                if part.isMe { me[index] = true } else { others[index] = true }
            }
        }
        return zip(me, others).map { me, other in
            [!me && !other ? 1 : 0, me && !other ? 1 : 0, !me && other ? 1 : 0, me && other ? 1 : 0]
        }
    }

    // MARK: Choosing words

    private enum Token {
        static let end = 50257, noTimes = 50364, firstTime = 50365
        /// Start, English, write down.
        static let prompt: [Int32] = [50258, 50259, 50360]
        /// Symbols and markers Whisper should never write.
        static let never = [
            1, 2, 7, 8, 9, 10, 14, 25, 26, 27, 28, 29, 31, 58, 59, 60, 61, 62, 63, 90, 91, 92, 93, 359, 503, 522, 542, 873, 893,
            902, 918, 922, 931, 1350, 1853, 1982, 2460, 2627, 3246, 3253, 3268, 3536, 3846, 3961, 4183, 4667, 6585, 6647, 7273,
            9061, 9383, 10428, 10929, 11938, 12033, 12331, 12562, 13793, 14157, 14635, 15265, 15618, 16553, 16604, 18362, 18956,
            20075, 21675, 22520, 26130, 26161, 26435, 28279, 29464, 31650, 32302, 32470, 36865, 42863, 47425, 49870, 50254, 50258,
            50359, 50360, 50361, 50362, 50363,
        ]
    }

    /// Always takes the likeliest token that the rules allow.
    private func generate(_ encoded: MLXArray) -> [Int] {
        var memory = network.memory(of: encoded)
        var next = Token.prompt, tokens: [Int] = []
        while Token.prompt.count + tokens.count < Size.longestText {
            let scores = network.decode(next, &memory).asType(.float32)
            eval([scores] + memory.arrays)
            let token = Self.pick(scores.asArray(Float.self), after: tokens)
            if token == Token.end { break }
            tokens.append(token)
            next = [Int32(token)]
        }
        return tokens
    }

    /// Whisper's rules for time markers: they come in pairs around text and never go back in time.
    static func pick(_ raw: [Float], after tokens: [Int]) -> Int {
        var scores = raw
        for token in Token.never { scores[token] = -.infinity }
        let end = scores[Token.end]
        scores[Token.noTimes] = -.infinity
        func forbid(_ range: Range<Int>) { for token in range { scores[token] = -.infinity } }

        let isTime = tokens.suffix(2).map { $0 >= Token.firstTime }
        let lastIsTime = isTime.last ?? false, beforeIsTime = isTime.count < 2 || isTime[0]
        if lastIsTime { beforeIsTime ? forbid(Token.firstTime..<scores.count) : forbid(0..<Token.end) }
        if let last = tokens.last(where: { $0 >= Token.firstTime }) {
            forbid(Token.firstTime..<min(scores.count, lastIsTime && !beforeIsTime ? last : last + 1))
        }
        if tokens.isEmpty { forbid(0..<Token.firstTime) }

        // If a time marker is likelier than any single word, it has to be one.
        let times = scores[Token.firstTime...], top = times.max()!
        let allTimes = top.isFinite ? top + log(times.reduce(0) { $0 + exp($1 - top) }) : -.infinity
        if allTimes > scores[..<Token.firstTime].max()! { forbid(0..<Token.firstTime) }
        // Nothing to say at all is allowed too.
        if tokens.isEmpty { scores[Token.end] = end }
        return scores.indices.max { scores[$0] < scores[$1] }!
    }

    /// What to keep from a window, and how far to move on. An unfinished sentence at the end is read again.
    private func split(_ tokens: [Int], available: Int) -> (tokens: [Int], advance: Int) {
        let isTime = tokens.map { $0 >= Token.firstTime }
        let pairs = tokens.indices.dropLast().filter { isTime[$0] && isTime[$0 + 1] }
        if let last = pairs.last {
            if isTime.suffix(2) == [false, true] { return (tokens, available) }
            let advance = (tokens[last] - Token.firstTime) * 2
            return (Array(tokens[...(last + 1)]), advance > 0 ? advance : available)
        }
        let times = tokens.filter { $0 >= Token.firstTime }
        if times.count == 1, times[0] - Token.firstTime > 200 { return ([], (times[0] - Token.firstTime) * 2 - 100) }
        return (times.count == 1 || tokens.count > 1 ? tokens : [], available)
    }

    // MARK: Spelling

    private func spell(_ tokens: [Int]) -> String {
        var bytes = Data()
        for token in tokens { bytes += token < Token.end ? words[token] ?? Data() : Data([0x20]) }
        return String(decoding: bytes, as: UTF8.self).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The vocabulary file writes every byte as a visible character, so turn those back into bytes.
    private static func readWords(_ file: URL) throws -> [Data?] {
        let visible = Array(33...126) + Array(161...172) + Array(174...255)
        var bytes: [Unicode.Scalar: UInt8] = [:], extra = 256
        for byte in 0...255 {
            if visible.contains(byte) {
                bytes[Unicode.Scalar(UInt8(byte))] = UInt8(byte)
            } else {
                bytes[Unicode.Scalar(extra)!] = UInt8(byte)
                extra += 1
            }
        }
        let vocabulary = try JSONDecoder().decode([String: Int].self, from: Data(contentsOf: file))
        var words = [Data?](repeating: nil, count: Token.end)
        for (word, token) in vocabulary where token < Token.end {
            words[token] = Data(word.unicodeScalars.compactMap { bytes[$0] })
        }
        return words
    }
}
