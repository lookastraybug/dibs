import AVFoundation

/// Turns live buffers in any format into 16 kHz mono samples.
/// Used from one thread at a time: the microphone's, or the one playing a file.
public final class LiveConverter: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let output: AVAudioFormat

    public init?(from source: AVAudioFormat) {
        guard let output = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: Double(AudioClip.sampleRate), channels: 1, interleaved: false),
            let converter = AVAudioConverter(from: source, to: output)
        else { return nil }
        self.converter = converter
        self.output = output
    }

    public func samples(from buffer: AVAudioPCMBuffer) -> [Float] {
        let ratio = output.sampleRate / buffer.format.sampleRate
        guard let result = AVAudioPCMBuffer(
            pcmFormat: output, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024)
        else { return [] }
        nonisolated(unsafe) var pending: AVAudioPCMBuffer? = buffer
        converter.convert(to: result, error: nil) { _, state in
            guard let next = pending else {
                state.pointee = .noDataNow
                return nil
            }
            pending = nil
            state.pointee = .haveData
            return next
        }
        return Array(UnsafeBufferPointer(start: result.floatChannelData![0], count: Int(result.frameLength)))
    }
}
