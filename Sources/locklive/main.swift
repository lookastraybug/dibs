// Listens while I dictate, and reports when I spoke. live/live.py starts this and turns my speech into text.
//
//   locklive <folder>
//
// Commands arrive as lines on stdin, and every answer is one line of JSON on stdout:
//   enroll <seconds>      record my voice from the microphone
//   enroll-file <path>    use a recording instead
//   start, stop           record one dictation from the microphone
//   play <path>           pretend a recording is the microphone, at real speed
//   forget                drop everything learned since enrollment

import Foundation
import LiveListening
import LockCore

struct UnknownCommand: Error, CustomStringConvertible {
    var line: String
    var description: String { "Unknown command: \(line)" }
}

func send(_ message: [String: Any]) {
    guard var line = try? JSONSerialization.data(withJSONObject: message) else { return }
    line.append(UInt8(ascii: "\n"))
    FileHandle.standardOutput.write(line)
}

func reportReady(_ session: ListeningSession, new: Int = 0) async {
    send(["event": "ready", "enrolled": await session.isEnrolled, "learned": await session.learned, "new": new])
}

/// Reports what I said as soon as it is known, then learns from it.
func report(_ session: ListeningSession, in folder: URL) async throws {
    let heard = try await session.finish()
    let start = ContinuousClock.now
    let audio = folder.appending(path: "last.wav")
    try? FileManager.default.removeItem(at: audio)
    if !heard.clip.samples.isEmpty { try heard.clip.write(to: audio) }
    var timings = heard.timings
    timings["save"] = (ContinuousClock.now - start) / .seconds(1)
    send([
        "event": "heard", "audio": audio.path, "seconds": heard.clip.duration, "loudness": heard.clip.loudness,
        "labels": heard.labels, "speakers": heard.matches, "timings": timings,
    ])
    await reportReady(session, new: try await session.settle())
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: locklive <folder>\n".utf8))
    exit(1)
}
setvbuf(stdout, nil, _IONBF, 0)
do {
    let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let session = try await ListeningSession(
        folder: folder,
        models: URL(fileURLWithPath: "models", isDirectory: true))
    let microphone = Microphone()
    await reportReady(session)
    while let line = readLine() {
        let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
        do {
            switch (parts.first, parts.count) {
            case ("enroll", 2):
                let length = Double(parts[1]) ?? 10
                let clip = try await microphone.record(seconds: length) { send(["event": "recording"]) }
                try await session.enroll(clip)
                await reportReady(session)
            case ("enroll-file", 2):
                let clip = try AudioClip(contentsOf: URL(fileURLWithPath: parts[1]))
                try await session.enroll(clip[0..<10 * AudioClip.sampleRate])
                await reportReady(session)
            case ("start", 1):
                try await session.listen(to: microphone.start())
                send(["event": "recording"])
            case ("stop", 1):
                await microphone.stop()
                try await report(session, in: folder)
            case ("play", 2):
                try await session.listen(to: play(URL(fileURLWithPath: parts[1])))
                try await report(session, in: folder)
            case ("forget", 1):
                try await session.forget()
                await reportReady(session)
            default: throw UnknownCommand(line: line)
            }
        } catch {
            await session.recover()
            send(["event": "error", "message": "\(error)"])
        }
    }
} catch {
    send(["event": "error", "message": "\(error)"])
    exit(1)
}
