import CryptoKit
import DiCoW
import Foundation
import LiveListening

/// How exact the numbers in DiCoW are. Standard is half the size and faster, and did as well in the tests.
nonisolated enum Precision: String, CaseIterable {
    case standard, full

    var label: String {
        switch self {
        case .standard: "Standard (faster)"
        case .full: "Full precision (slower)"
        }
    }
}

/// Gets every speech model from its public page, once. DiCoW comes ready to use in 8 bits. The original, which is much
/// larger, is only for full precision or when the small one is not available, and is converted here for the GPU.
@Observable
final class ModelDownload {
    /// Always these exact files, so a changed or broken one is never used.
    private struct Page {
        var address: String, fingerprint: String
    }
    private static let small = Page(
        address: "https://huggingface.co/aryabhushan/dibs-dicow-8bit/resolve/0b49f6f915707f58179c7a790821518f1279a935",
        fingerprint: "3ffafc648851e6aaa097293534a455f3971f986dc26196e11d5c596012df9b29")
    private static let original = Page(
        address: "https://huggingface.co/BUT-FIT/DiCoW_v3_3/resolve/c34b64d9a9c5148c65fd355bb188d60343a6b44f",
        fingerprint: "73dee45746bb4a6e5e99d8553f582a70b21b6f1499dea68433d6a7178eb4183b")
    private static let vocabulary = "6788c80b082e9b0d1393147d3a3e62ba19285ac0c82ace8e5ef00f37ead58971"  // The same on both.

    /// The small DiCoW is 0.87 GB of it.
    static let size: Int64 = 1_410_000_000
    static let fullSize: Int64 = 3_570_000_000
    private static let dicowShare = 0.62

    /// From 0 to 1, or nil when nothing is downloading.
    private(set) var progress: Double?
    /// For pictures of the screens.
    func pretend(_ progress: Double?) { self.progress = progress }
    /// Everything is here, and is being made ready.
    private(set) var isPreparing = false
    private let folder: URL
    private var getting: Task<Void, any Error>?
    /// Where a download that lost its connection can go on.
    private var unfinished: (address: URL, data: Data)?

    init(folder: URL) { self.folder = folder }

    private var full: URL { folder.appending(path: "dicow-mlx") }
    private var standard: URL { folder.appending(path: "dicow-mlx-8bit") }
    private func isHere(_ model: URL) -> Bool { FileManager.default.fileExists(atPath: model.appending(path: "model.safetensors").path) }

    var hasFull: Bool { isHere(full) }
    var isDone: Bool { (hasFull || isHere(standard)) && ListeningSession.hasModels(in: folder) }

    /// Where DiCoW is. The standard one is made from the full one when only that is here, which takes less than a second.
    func dicow(_ precision: Precision) async throws -> URL {
        if precision == .full { return full }
        if !isHere(standard) { try await make(standard) { [full] in try shrink(full, to: $0, bits: 8) } }
        return standard
    }

    /// Finished under another name first, so a half-written model is never used.
    private func make(_ model: URL, _ write: @escaping @Sendable (URL) throws -> Void) async throws {
        let partial = model.appendingPathExtension("partial")
        try? FileManager.default.removeItem(at: partial)
        defer { try? FileManager.default.removeItem(at: partial) }
        try await Task.detached { try write(partial) }.value
        try Task.checkCancellation()
        try? FileManager.default.removeItem(at: model)
        try FileManager.default.moveItem(at: partial, to: model)
    }

    /// Returns when everything the app needs is here. Throws `CancellationError` after `cancel()`.
    /// `listening` runs once the models for live text and voices are here, before DiCoW.
    func get(listening: @escaping () async -> Void = {}) async throws { try await run { try await self.getAll(listening) } }

    /// Gets the original DiCoW, for full precision.
    func getFull() async throws { try await run { try await self.getOriginal(from: 0) } }

    private func run(_ work: @escaping () async throws -> Void) async throws {
        guard getting == nil else { throw CancellationError() }
        let task = Task { try await work() }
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
            throw error
        }
    }

    func cancel() {
        unfinished = nil
        getting?.cancel()
    }

    private func getAll(_ listening: () async -> Void) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try needSpace(3)
        try await ListeningSession.getModels(in: folder) { part in
            Task { @MainActor in self.report(part * (1 - Self.dicowShare)) }
        }
        try Task.checkCancellation()
        await listening()
        guard !hasFull, !isHere(standard) else { return }
        do {
            try await getSmall()
        } catch is BadDownload {
            try await getOriginal(from: 1 - Self.dicowShare)
        }
    }

    private func needSpace(_ gigabytes: Int64) throws {
        let space = try folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
        if let space, space < gigabytes * 1_000_000_000 { throw DictationError(description: "Needs \(gigabytes) GB of free space.") }
    }

    private func report(_ part: Double) {
        guard let progress else { return }
        self.progress = max(progress, part)
    }

    private func getSmall() async throws {
        let (weights, words) = try await files(of: Self.small, from: 1 - Self.dicowShare)
        defer { for file in [weights, words] { try? FileManager.default.removeItem(at: file) } }
        try await make(standard) { target in
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: weights, to: target.appending(path: "model.safetensors"))
            try FileManager.default.moveItem(at: words, to: target.appending(path: "vocab.json"))
        }
    }

    private func getOriginal(from start: Double) async throws {
        try needSpace(6)  // The download and the converted one are both on disk for a moment.
        let (weights, words) = try await files(of: Self.original, from: start)
        defer { for file in [weights, words] { try? FileManager.default.removeItem(at: file) } }
        try await make(full) { try convert(weights, words: words, to: $0) }
    }

    private func files(of page: Page, from start: Double) async throws -> (weights: URL, words: URL) {
        let words = try await download("vocab.json", of: page, fingerprint: Self.vocabulary)
        do {
            let weights = try await download("model.safetensors", of: page, fingerprint: page.fingerprint) { part in
                Task { @MainActor in self.report(start + part * (1 - start)) }
            }
            return (weights, words)
        } catch {
            try? FileManager.default.removeItem(at: words)
            throw error
        }
    }

    private func download(
        _ name: String, of page: Page, fingerprint: String, progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> URL {
        let address = URL(string: page.address)!.appending(path: name)
        let watcher = DownloadWatcher(report: progress)
        let download: URL, response: URLResponse
        do {
            if let unfinished, unfinished.address == address {
                (download, response) = try await URLSession.shared.download(resumeFrom: unfinished.data, delegate: watcher)
            } else {
                (download, response) = try await URLSession.shared.download(from: address, delegate: watcher)
            }
        } catch let error as URLError {
            if let data = error.downloadTaskResumeData { unfinished = (address, data) }
            throw error
        }
        self.unfinished = nil
        // MLX goes by the file's extension.
        let file = download.deletingLastPathComponent().appending(path: "\(UUID().uuidString)-\(name)")
        try FileManager.default.moveItem(at: download, to: file)
        do {
            guard let status = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= status else {
                throw BadDownload(description: "The download page did not answer.")
            }
            isPreparing = name == "model.safetensors"
            guard try await Self.hash(of: file) == fingerprint else { throw BadDownload(description: "The download was damaged.") }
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

/// The page is gone, or has something else on it. Losing the connection is not one of these.
private nonisolated struct BadDownload: Error, CustomStringConvertible {
    var description: String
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
