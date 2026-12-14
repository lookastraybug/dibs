import Foundation

struct TranscriberError: Error, CustomStringConvertible {
    var description: String
    static let stopped = Self(description: "The speech engine stopped.")
}

/// DiCoW in a Python process that only this app can talk to, over a pipe.
final class Transcriber {
    private let project: URL
    private var process: Process?
    private var requests: FileHandle?
    private var answers: AsyncLineSequence<FileHandle.AsyncBytes>.AsyncIterator?

    private struct Answer: Decodable {
        var text: String?
        var error: String?
    }

    init(project: URL) { self.project = project }

    /// Starts the process if needed, and returns once it is warm.
    func start() async throws {
        if process?.isRunning == true { return }
        let process = Process()
        process.executableURL = project.appending(path: "bench/.venv/bin/python")
        process.arguments = ["-W", "ignore", project.appending(path: "app/transcriber.py").path]
        process.currentDirectoryURL = project
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        try process.run()
        self.process = process
        requests = input.fileHandleForWriting
        answers = output.fileHandleForReading.bytes.lines.makeAsyncIterator()
        _ = try await answer()
    }

    func transcribe(_ audio: URL, labels: [[Any]]) async throws -> String {
        do {
            return try await request(audio, labels: labels)
        } catch where process == nil {
            // The engine stopped. The recording is still here, so start it again and try once more.
            return try await request(audio, labels: labels)
        }
    }

    private func request(_ audio: URL, labels: [[Any]]) async throws -> String {
        try await start()
        var line = try JSONSerialization.data(withJSONObject: ["audio": audio.path, "labels": labels])
        line.append(UInt8(ascii: "\n"))
        do {
            try requests?.write(contentsOf: line)
        } catch {
            process = nil
            throw TranscriberError.stopped
        }
        return try await answer().text ?? ""
    }

    private func answer() async throws -> Answer {
        guard var lines = answers, let line = try await lines.next() else {
            process = nil
            throw TranscriberError.stopped
        }
        answers = lines
        let answer = try JSONDecoder().decode(Answer.self, from: Data(line.utf8))
        if let error = answer.error { throw TranscriberError(description: error) }
        return answer
    }
}
