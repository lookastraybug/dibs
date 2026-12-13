/// One way of typing only the enrolled speaker. Every direction gets the same audio and returns the same result.
public protocol Direction: Sendable {
    var name: String { get }
    func enroll(_ clip: AudioClip) async throws
    func transcribe(_ clip: AudioClip) async throws -> DirectionResult
}

public struct DirectionResult: Sendable {
    public var text: String
    public var chunks: [ChunkReport]

    public init(text: String, chunks: [ChunkReport]) {
        self.text = text
        self.chunks = chunks
    }
}

public struct ChunkReport: Sendable {
    public var start: Double
    public var duration: Double
    public var loudness: Float
    /// Voiceprint match, when the direction has one.
    public var similarity: Float?
    public var kept: Bool
    public var text: String
    /// Seconds spent in each named step.
    public var timings: [String: Double]

    public init(
        start: Double, duration: Double, loudness: Float, similarity: Float?,
        kept: Bool, text: String, timings: [String: Double]
    ) {
        self.start = start
        self.duration = duration
        self.loudness = loudness
        self.similarity = similarity
        self.kept = kept
        self.text = text
        self.timings = timings
    }
}

// Model steps that directions can share or swap.

public protocol SpeechDetector: Sendable {
    /// Speech regions as sample ranges.
    func speech(in clip: AudioClip) async throws -> [Range<Int>]
}

public protocol VoiceprintModel: Sendable {
    func voiceprint(of clip: AudioClip) async throws -> [Float]
}

public protocol SpeakerTracker: Sendable {
    func enroll(_ clip: AudioClip) async throws
    /// Sample ranges where the enrolled speaker talks, alone or over someone else.
    func mySpeech(in clip: AudioClip) async throws -> [Range<Int>]
}

public protocol Transcriber: Sendable {
    func text(for clip: AudioClip) async throws -> String
}
