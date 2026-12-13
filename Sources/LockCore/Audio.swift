import AVFoundation

public enum AudioError: Error {
    case unreadable(URL)
    case silent
    case invalidOverlap(Double)
}

/// 16 kHz mono audio, the format every direction receives.
public struct AudioClip: Sendable {
    public static let sampleRate = 16_000
    public var samples: [Float]

    public init(samples: [Float]) { self.samples = samples }

    public var duration: Double { Double(samples.count) / Double(Self.sampleRate) }

    public var rms: Float {
        guard !samples.isEmpty else { return 0 }
        let energy = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
        return Float((energy / Double(samples.count)).squareRoot())
    }

    /// Loudness in dB relative to full scale.
    public var loudness: Float { 20 * log10(max(rms, 1e-7)) }

    public subscript(range: Range<Int>) -> AudioClip {
        AudioClip(samples: Array(samples[range.clamped(to: 0..<samples.count)]))
    }

    private static var format: AVAudioFormat {
        AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: Double(sampleRate), channels: 1, interleaved: false)!
    }

    public init(contentsOf url: URL) throws {
        let file = try AVAudioFile(forReading: url)
        let source = file.processingFormat
        guard file.length > 0,
            let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(file.length)),
            let converter = AVAudioConverter(from: source, to: Self.format)
        else { throw AudioError.unreadable(url) }
        // read(into:) may return fewer frames than requested, so read until the end.
        guard let block = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: 65_536) else {
            throw AudioError.unreadable(url)
        }
        while file.framePosition < file.length {
            try file.read(into: block)
            if block.frameLength == 0 { break }
            for channel in 0..<Int(source.channelCount) {
                input.floatChannelData![channel].advanced(by: Int(input.frameLength))
                    .update(from: block.floatChannelData![channel], count: Int(block.frameLength))
            }
            input.frameLength += block.frameLength
        }

        let ratio = Double(Self.sampleRate) / source.sampleRate
        let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 4096
        guard let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: capacity) else {
            throw AudioError.unreadable(url)
        }
        nonisolated(unsafe) var pending: AVAudioPCMBuffer? = input
        var failure: NSError?
        let status = converter.convert(to: output, error: &failure) { _, state in
            guard let buffer = pending else {
                state.pointee = .endOfStream
                return nil
            }
            pending = nil
            state.pointee = .haveData
            return buffer
        }
        if status == .error { throw failure ?? AudioError.unreadable(url) }
        samples = Array(UnsafeBufferPointer(start: output.floatChannelData![0], count: Int(output.frameLength)))
    }

    public func write(to url: URL) throws {
        guard !samples.isEmpty,
            let buffer = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: AVAudioFrameCount(samples.count))
        else { throw AudioError.silent }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer {
            buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count)
        }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: Self.sampleRate,
            AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
        ]
        let file = try AVAudioFile(
            forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: buffer)
    }
}

/// Mixes the other speaker over the end of my clip.
/// - overlap: share of my clip they talk over, 0 to 1. They keep talking after I stop.
/// - otherLevel: their loudness compared with mine, in dB.
public func mix(me: AudioClip, other: AudioClip, overlap: Double, otherLevel: Float) throws -> AudioClip {
    guard (0...1).contains(overlap) else { throw AudioError.invalidOverlap(overlap) }
    guard me.rms > 0, other.rms > 0 else { throw AudioError.silent }
    let gain = me.rms / other.rms * pow(10, otherLevel / 20)
    let offset = Int((Double(me.samples.count) * (1 - overlap)).rounded())
    var mixed = me.samples
    mixed += [Float](repeating: 0, count: max(0, offset + other.samples.count - mixed.count))
    for (index, sample) in other.samples.enumerated() { mixed[offset + index] += sample * gain }
    // Scale the whole mix down if it would clip. The balance between voices stays the same.
    let peak = mixed.reduce(Float(0)) { max($0, abs($1)) }
    if peak > 0.99 { mixed = mixed.map { $0 * 0.99 / peak } }
    return AudioClip(samples: mixed)
}

/// Splits speech regions into equal pieces no longer than `seconds`, so no tiny piece is left at the end.
public func chunks(of speech: [Range<Int>], seconds: Double = 5) -> [Range<Int>] {
    let size = max(1, Int(seconds * Double(AudioClip.sampleRate)))
    return speech.flatMap { region -> [Range<Int>] in
        let count = (region.count + size - 1) / size
        return (0..<count).map {
            let start = region.lowerBound + region.count * $0 / count
            let end = region.lowerBound + region.count * ($0 + 1) / count
            return start..<end
        }
    }
}

/// The audio where one speaker talks and nobody else does.
public func alone(_ mine: [Range<Int>], without others: [Range<Int>], in clip: AudioClip) -> AudioClip {
    var keep = [Bool](repeating: false, count: clip.samples.count)
    for range in mine { for index in range.clamped(to: 0..<keep.count) { keep[index] = true } }
    for range in others { for index in range.clamped(to: 0..<keep.count) { keep[index] = false } }
    return AudioClip(samples: zip(clip.samples, keep).filter(\.1).map(\.0))
}
