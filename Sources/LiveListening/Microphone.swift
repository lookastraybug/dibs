import AVFoundation
import LockCore

public enum ListeningError: Error, CustomStringConvertible {
    case noMicrophone, microphoneDenied, notEnrolled, tooLittleSpeech(Double), notRecording

    public var description: String {
        switch self {
        case .noMicrophone: "No microphone found."
        case .microphoneDenied: "No access to the microphone. Allow it in System Settings > Privacy & Security > Microphone."
        case .notEnrolled: "Enroll first."
        case .tooLittleSpeech(let seconds): String(format: "Only heard %.0f s of speech. Try again, a bit louder.", seconds)
        case .notRecording: "Not recording."
        }
    }
}

/// The microphone as a stream of 16 kHz samples.
public actor Microphone {
    private let engine = AVAudioEngine()
    private var continuation: AsyncStream<[Float]>.Continuation?

    public init() {}

    public func start() async throws -> AsyncStream<[Float]> {
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw ListeningError.microphoneDenied }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, let converter = LiveConverter(from: format) else { throw ListeningError.noMicrophone }
        let (stream, continuation) = AsyncStream.makeStream(of: [Float].self)
        self.continuation = continuation
        tap(input, format: format, converter: converter, into: continuation)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            throw error
        }
        return stream
    }

    public func stop() async {
        guard continuation != nil else { return }
        // The last words are still on their way from the microphone.
        try? await Task.sleep(for: .milliseconds(120))
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        continuation?.finish()
        continuation = nil
    }

    /// Records for a fixed time. `started` runs once the microphone is on.
    public func record(seconds: Double, started: @Sendable () async -> Void) async throws -> AudioClip {
        let stream = try await start()
        await started()
        var clip = AudioClip(samples: [])
        for await samples in stream {
            clip.samples += samples
            if clip.duration >= seconds { break }
        }
        await stop()
        return clip
    }
}

/// Outside the actor, because the microphone calls this block on its own thread.
private func tap(
    _ input: AVAudioInputNode, format: AVAudioFormat, converter: LiveConverter, into continuation: AsyncStream<[Float]>.Continuation
) {
    input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in
        continuation.yield(converter.samples(from: buffer))
    }
}

/// Plays a file at real speed through the same conversion as the microphone.
public func play(_ url: URL) throws -> AsyncStream<[Float]> {
    let file = try AVAudioFile(forReading: url)
    guard let converter = LiveConverter(from: file.processingFormat) else { throw AudioError.unreadable(url) }
    let frames = AVAudioFrameCount(file.processingFormat.sampleRate / 10)
    let (stream, continuation) = AsyncStream.makeStream(of: [Float].self)
    Task.detached {
        let start = ContinuousClock.now
        var sent = 0
        while file.framePosition < file.length,
            let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames),
            (try? file.read(into: buffer, frameCount: frames)) != nil, buffer.frameLength > 0
        {
            sent += 1
            try? await Task.sleep(until: start + .milliseconds(100 * sent))
            continuation.yield(converter.samples(from: buffer))
        }
        continuation.finish()
    }
    return stream
}
