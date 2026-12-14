import FluidAudio
import Foundation
import LockCore

public enum FluidModelsError: Error {
    case notDownloaded
    case notEnrolled
    case cannotRead
    case unknownVariant(String)
}

/// FluidAudio's voice detection, voiceprint and Parakeet models, stored in one folder.
public actor FluidModels: SpeechDetector, VoiceprintModel, Transcriber {
    private let detector: VadManager
    private let diarizer: DiarizerManager
    private let asr: AsrManager?

    public static func areDownloaded(in directory: URL) -> Bool {
        FileManager.default.fileExists(atPath: directory.appending(path: ".complete").path)
    }

    /// Downloads nothing unless `download` is true. `progress` goes from 0 to 1.
    public init(directory: URL, download: Bool = false, reads: Bool = true, progress: @escaping @Sendable (Double) -> Void = { _ in }) async throws {
        guard download || Self.areDownloaded(in: directory) else {
            throw FluidModelsError.notDownloaded
        }
        // FluidAudio chooses each model's folder name and puts it beside the folder it is given.
        let folder = { (standard: URL) in directory.appending(path: standard.lastPathComponent) }

        // The three models are about 1, 14 and 483 MB. FluidAudio counts loading as the second half.
        let report = { (start: Double, share: Double) in
            { @Sendable (now: DownloadProgress) in progress(start + share * min(1, now.fractionCompleted * 2)) }
        }
        detector = try await VadManager(modelDirectory: directory, progressHandler: report(0, 0.01))
        try Task.checkCancellation()
        let diarizer = DiarizerManager()
        diarizer.initialize(models: try await DiarizerModels.download(to: folder(DiarizerModels.defaultModelsDirectory()), progressHandler: report(0.01, 0.03)))
        try Task.checkCancellation()
        self.diarizer = diarizer
        guard reads else {
            asr = nil
            return
        }
        let asr = AsrManager()
        self.asr = asr
        try await asr.loadModels(
            AsrModels.downloadAndLoad(to: folder(AsrModels.defaultCacheDirectory(for: .v3)), version: .v3, progressHandler: report(0.04, 0.96)))
        try Data().write(to: directory.appending(path: ".complete"))
    }

    public func speech(in clip: AudioClip) async throws -> [Range<Int>] {
        // Prefer cutting long speech at a pause. Padding can add 0.2 s, so stay under 5 s.
        let config = VadSegmentationConfig(maxSpeechDuration: 4.8)
        return try await detector.segmentSpeech(clip.samples, config: config).compactMap {
            let start = $0.startSample(sampleRate: AudioClip.sampleRate)
            let end = min($0.endSample(sampleRate: AudioClip.sampleRate), clip.samples.count)
            return end > start ? start..<end : nil
        }
    }

    public func voiceprint(of clip: AudioClip) async throws -> [Float] {
        try diarizer.extractSpeakerEmbedding(from: clip.samples)
    }

    public func text(for clip: AudioClip) async throws -> String {
        guard let asr else { throw FluidModelsError.cannotRead }
        var state = TdtDecoderState.make(decoderLayers: await asr.decoderLayerCount)
        // Parakeet rejects very short audio, so a lone short word gets trailing silence up to 1 s.
        let silence = [Float](repeating: 0, count: max(0, AudioClip.sampleRate - clip.samples.count))
        return try await asr.transcribe(clip.samples + silence, decoderState: &state, language: .english).text
    }
}
