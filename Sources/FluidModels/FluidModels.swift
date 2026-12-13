import FluidAudio
import Foundation
import LockCore

public enum FluidModelsError: Error {
    case notDownloaded
    case notEnrolled
    case unknownVariant(String)
}

/// FluidAudio's voice detection, voiceprint and Parakeet models, stored in one folder.
public actor FluidModels: SpeechDetector, VoiceprintModel, Transcriber {
    private let detector: VadManager
    private let diarizer: DiarizerManager
    private let asr: AsrManager

    /// Downloads nothing unless `download` is true.
    public init(directory: URL, download: Bool = false) async throws {
        let marker = directory.appending(path: ".complete")
        guard download || FileManager.default.fileExists(atPath: marker.path) else {
            throw FluidModelsError.notDownloaded
        }
        // FluidAudio chooses each model's folder name and puts it beside the folder it is given.
        let folder = { (standard: URL) in directory.appending(path: standard.lastPathComponent) }

        detector = try await VadManager(modelDirectory: directory)
        let diarizer = DiarizerManager()
        diarizer.initialize(models: try await DiarizerModels.download(to: folder(DiarizerModels.defaultModelsDirectory())))
        self.diarizer = diarizer
        asr = AsrManager()
        try await asr.loadModels(
            AsrModels.downloadAndLoad(to: folder(AsrModels.defaultCacheDirectory(for: .v3)), version: .v3))
        try Data().write(to: marker)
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
        var state = TdtDecoderState.make(decoderLayers: await asr.decoderLayerCount)
        // Parakeet rejects very short audio, so a lone short word gets trailing silence up to 1 s.
        let silence = [Float](repeating: 0, count: max(0, AudioClip.sampleRate - clip.samples.count))
        return try await asr.transcribe(clip.samples + silence, decoderState: &state, language: .english).text
    }
}
