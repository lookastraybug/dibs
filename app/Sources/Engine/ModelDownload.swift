import CryptoKit
import DiCoW
import Foundation
import LiveListening

/// Gets every speech model from its makers' public page, once. DiCoW is converted here for the GPU.
@Observable
final class ModelDownload {
    /// Always these exact files, so a changed or broken one is never used.
    private static let page = URL(string: "https://huggingface.co/BUT-FIT/DiCoW_v3_3/resolve/c34b64d9a9c5148c65fd355bb188d60343a6b44f")!
    private static let fingerprints = [
        "model.safetensors": "73dee45746bb4a6e5e99d8553f582a70b21b6f1499dea68433d6a7178eb4183b",
        "vocab.json": "6788c80b082e9b0d1393147d3a3e62ba19285ac0c82ace8e5ef00f37ead58971",
    ]
    /// DiCoW is 3.57 GB of it.
    static let size: Int64 = 4_110_000_000
    private static let dicowShare = 0.87
    /// The download and the converted DiCoW are both on disk for a moment.
    private static let neededSpace: Int64 = 6_000_000_000

    /// From 0 to 1, or nil when nothing is downloading.
    private(set) var progress: Double?
    /// Everything is here, and is being made ready.
    private(set) var isPreparing = false
    private let folder: URL
    private var getting: Task<Void, any Error>?
    /// Where a download that lost its connection can go on.
    private var unfinished: Data?

    init(folder: URL) { self.folder = folder }

    var dicow: URL { folder.appending(path: "dicow-mlx") }
    private var hasDiCoW: Bool { FileManager.default.fileExists(atPath: dicow.appending(path: "model.safetensors").path) }
    var isDone: Bool { hasDiCoW && ListeningSession.hasModels(in: folder) }

    /// Returns when everything is here. Throws `CancellationError` after `cancel()`.
    func get() async throws {
        guard getting == nil else { return }
        let task = Task { try await getAll() }
        getting = task
        progress = 0
        defer {
            getting = nil
            progress = nil
            isPreparing = false
        }
        do {
            try await task.value
        } catch {
            if task.isCancelled { throw CancellationError() }
            unfinished = (error as? URLError)?.downloadTaskResumeData
            throw error
        }
    }

    func cancel() {
        unfinished = nil
        getting?.cancel()
    }

    private func getAll() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let space = try folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
        if !hasDiCoW, let space, space < Self.neededSpace { throw DictationError(description: "Needs 6 GB of free space.") }
        try await ListeningSession.getModels(in: folder) { part in
            Task { @MainActor in self.report(part * (1 - Self.dicowShare)) }
        }
        try Task.checkCancellation()
        if !hasDiCoW { try await getDiCoW() }
    }

    private func report(_ part: Double) {
        guard let progress else { return }
        self.progress = max(progress, part)
    }

    private func getDiCoW() async throws {
        let words = try await download("vocab.json")
        defer { try? FileManager.default.removeItem(at: words) }
        let checkpoint = try await download("model.safetensors", resuming: unfinished) { part in
            Task { @MainActor in self.report(1 - Self.dicowShare + part * Self.dicowShare) }
        }
        defer { try? FileManager.default.removeItem(at: checkpoint) }
        // Finished under another name first, so a half-written model is never used.
        let partial = folder.appending(path: "dicow-mlx.partial")
        try? FileManager.default.removeItem(at: partial)
        defer { try? FileManager.default.removeItem(at: partial) }
        try await Task.detached { try convert(checkpoint, words: words, to: partial) }.value
        try Task.checkCancellation()
        try? FileManager.default.removeItem(at: dicow)
        try FileManager.default.moveItem(at: partial, to: dicow)
    }

    private func download(
        _ name: String, resuming unfinished: Data? = nil, progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> URL {
        let watcher = DownloadWatcher(report: progress)
        let (download, response) =
            if let unfinished {
                try await URLSession.shared.download(resumeFrom: unfinished, delegate: watcher)
            } else {
                try await URLSession.shared.download(from: Self.page.appending(path: name), delegate: watcher)
            }
        self.unfinished = nil
        // MLX goes by the file's extension.
        let file = download.deletingLastPathComponent().appending(path: "\(UUID().uuidString)-\(name)")
        try FileManager.default.moveItem(at: download, to: file)
        do {
            guard let status = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= status else {
                throw DictationError(description: "The download page did not answer.")
            }
            isPreparing = name == "model.safetensors"
            guard try await Self.hash(of: file) == Self.fingerprints[name] else { throw DictationError(description: "The download was damaged.") }
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
        return file
    }

    @concurrent private nonisolated static func hash(of file: URL) async throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let part = try autoreleasepool(invoking: { try handle.read(upToCount: 8 << 20) }), !part.isEmpty {
            try Task.checkCancellation()
            hash.update(data: part)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

/// Reports every tenth of a percent.
private nonisolated final class DownloadWatcher: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let report: @Sendable (Double) -> Void
    private var observation: NSKeyValueObservation?  // Set once, before the download starts.

    init(report: @escaping @Sendable (Double) -> Void) { self.report = report }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        observation = task.progress.observe(\.fractionCompleted, options: [.old, .new]) { [report] _, change in
            let now = ((change.newValue ?? 0) * 1000).rounded(.down)
            if now != ((change.oldValue ?? 0) * 1000).rounded(.down) { report(now / 1000) }
        }
    }
}
