import Foundation
import LockCore

let usage = """
    lockbench mix <me.wav> <other.wav> <overlap 0-1> <other level dB> <out.wav>
    lockbench score <output.txt> <my-script.txt> <other-script.txt>
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func clip(_ path: String) throws -> AudioClip { try AudioClip(contentsOf: URL(fileURLWithPath: path)) }
func text(_ path: String) throws -> String { try String(contentsOfFile: path, encoding: .utf8) }

let arguments = Array(CommandLine.arguments.dropFirst())
do {
    switch (arguments.first, arguments.count) {
    case ("mix", 6):
        guard let overlap = Double(arguments[3]), let level = Float(arguments[4]) else { fail(usage) }
        let out = URL(fileURLWithPath: arguments[5])
        if FileManager.default.fileExists(atPath: out.path) { fail("\(out.path) already exists") }
        let mixed = try mix(me: clip(arguments[1]), other: clip(arguments[2]), overlap: overlap, otherLevel: level)
        try mixed.write(to: out)
        print(String(format: "%.2f s  %.1f dBFS  %@", mixed.duration, mixed.loudness, out.path))
    case ("score", 4):
        let result = try score(output: text(arguments[1]), mine: text(arguments[2]), other: text(arguments[3]))
        print(String(format: "own WER %.1f%% (%d/%d)", result.wordErrorRate * 100, result.ownErrors, result.ownWords))
        print(String(format: "leak %.1f%% (%d/%d)", result.leakRate * 100, result.leakedWords, result.otherWords))
    default:
        fail(usage)
    }
} catch {
    fail("\(error)")
}
