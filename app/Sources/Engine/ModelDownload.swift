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
    /// How far the models for setting up the voice are, which come first.
    var listeningProgress: Double? { progress.map { min($0 / (1 - Self.dicowShare), 1) } }
    /// Everything is here, and is being made ready.
    private(set) var isPreparing = false
    private let folder: URL
    private var getting: Task<Void, any Error>?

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
    func getFull() async throws {
        clearDownloads()
        try await run { try await self.getOriginal(from: 0) }
    }

    /// Finished files left by a quit are dropped. Parts are kept to go on from.
    private func clearDownloads() {
        let parts = folder.appending(path: "downloads")
        for file in (try? FileManager.default.contentsOfDirectory(at: parts, includingPropertiesForKeys: nil)) ?? [] where file.pathExtension != "part" {
            try? FileManager.default.removeItem(at: file)
        }
    }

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
        getting?.cancel()
    }

    private func getAll(_ listening: () async -> Void) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        clearDownloads()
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

    /// Kept in a part file next to the models, so a lost connection or a quit goes on from where it stopped.
    private func download(
        _ name: String, of page: Page, fingerprint: String, progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> URL {
        var address = URL(string: page.address)!.appending(path: name)
        if let server = UserDefaults.standard.string(forKey: "modelServer"), let local = URL(string: server) {  // For tests.
            address = local.appending(path: address.path())
        }
        let parts = folder.appending(path: "downloads")
        try FileManager.default.createDirectory(at: parts, withIntermediateDirectories: true)
        let part = parts.appending(path: "\(fingerprint.prefix(16))-\(name).part")
        // A part kept from before may be what is wrong, so a damaged file is fetched once more from the start.
        for attempt in 1...2 {
            try await PartDownload(from: address, to: part, report: progress).run()
            isPreparing = name == "model.safetensors"
            if try await Self.hash(of: part) == fingerprint { break }
            try? FileManager.default.removeItem(at: part)
            isPreparing = false
            if attempt == 2 { throw BadDownload(description: "The download was damaged.") }
        }
        // MLX goes by the file's extension.
        let file = parts.appending(path: "\(UUID().uuidString)-\(name)")
        try FileManager.default.moveItem(at: part, to: file)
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

/// Gets one file into `file`, asking only for what is not there yet.
private nonisolated final class PartDownload: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let address: URL, file: URL, report: @Sendable (Double) -> Void
    // Touched only on the session's own queue, one call at a time.
    private var handle: FileHandle?
    private var have: Int64 = 0, total: Int64 = 0, shown = -1
    private var finished: CheckedContinuation<Void, any Error>?
    private var failure: (any Error)?

    init(from address: URL, to file: URL, report: @escaping @Sendable (Double) -> Void) {
        (self.address, self.file, self.report) = (address, file, report)
    }

    func run() async throws {
        if !FileManager.default.fileExists(atPath: file.path) { FileManager.default.createFile(atPath: file.path, contents: nil) }
        have = Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        var request = URLRequest(url: address, timeoutInterval: 30)
        if have > 0 { request.setValue("bytes=\(have)-", forHTTPHeaderField: "Range") }
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: queue)
        defer { session.invalidateAndCancel() }
        let task = session.dataTask(with: request)
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                queue.addOperation {
                    self.finished = continuation
                    task.resume()
                }
            }
        } onCancel: {
            task.cancel()
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse) async -> URLSession.ResponseDisposition {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        do {
            switch status {
            case 206:
                total = have + response.expectedContentLength
            case 200:  // The server sends all of it again.
                have = 0
                total = response.expectedContentLength
                try Data().write(to: file)
            case 416:  // Nothing is missing.
                return .cancel
            default:
                throw BadDownload(description: "The download page did not answer.")
            }
            handle = try FileHandle(forWritingTo: file)
            try handle?.seekToEnd()
            return .allow
        } catch {
            failure = error
            return .cancel
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        do {
            try handle?.write(contentsOf: data)
        } catch {
            failure = error
            return dataTask.cancel()
        }
        have += Int64(data.count)
        guard total > 0 else { return }
        let now = Int(Double(have) / Double(total) * 1000)
        if now != shown {
            shown = now
            report(Double(now) / 1000)
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        try? handle?.close()
        handle = nil
        let status = (task.response as? HTTPURLResponse)?.statusCode
        if let failure {
            finished?.resume(throwing: failure)
        } else if status == 416 {
            finished?.resume()
        } else if let error {
            finished?.resume(throwing: (error as? URLError)?.code == .cancelled ? CancellationError() : error)
        } else {
            finished?.resume()
        }
        finished = nil
    }
}
