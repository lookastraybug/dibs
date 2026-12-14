import AVFoundation
import DiCoW
import MLX

// Reads the same JSON lines as python_version.py: {"audio": "clip.wav", "labels": [["me", 0.5, 2.1]]}  ->  {"text": "...", "seconds": 0.6}
func samples(_ path: String) throws -> [Float] {
    let file = try AVAudioFile(forReading: URL(fileURLWithPath: path))
    guard file.processingFormat.sampleRate == 16_000, file.processingFormat.channelCount == 1,
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
    else { fatalError("\(path) is not 16 kHz mono") }
    try file.read(into: buffer)
    return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
}

// dicow-native convert <folder with the published checkpoint> <new folder>
if CommandLine.arguments[1] == "convert" {
    let folders = CommandLine.arguments[2...].map { URL(fileURLWithPath: $0) }
    try convert(folders[0].appending(path: "model.safetensors"), words: folders[0].appending(path: "vocab.json"), to: folders[1])
    exit(0)
}

// dicow-native shrink <bits> <model folder> <new folder>
if CommandLine.arguments[1] == "shrink" {
    let folders = CommandLine.arguments[3...].map { URL(fileURLWithPath: $0) }
    try shrink(folders[0], to: folders[1], bits: Int(CommandLine.arguments[2])!)
    exit(0)
}

setvbuf(stdout, nil, _IOLBF, 0)
let clock = ContinuousClock(), start = clock.now
let recognizer = try Recognizer(folder: URL(fileURLWithPath: CommandLine.arguments[1]))
await recognizer.warmUp()
print(#"{"ready": \#((clock.now - start) / .seconds(1))}"#)
while let line = readLine() {
    guard let request = try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
        let audio = request["audio"] as? String, let labels = request["labels"] as? [[Any]]
    else { fatalError("Not a request: \(line)") }
    let speakers = labels.map {
        Speech(isMe: $0[0] as? String == "me", start: ($0[1] as! NSNumber).doubleValue, end: ($0[2] as! NSNumber).doubleValue)
    }
    let clip = try samples(audio), began = clock.now
    let text = await recognizer.text(of: clip, speakers: speakers)
    let answer: [String: Any] = [
        "text": text, "seconds": (clock.now - began) / .seconds(1), "memory": Double(Memory.peakMemory) / 1e9,
    ]
    print(String(decoding: try JSONSerialization.data(withJSONObject: answer), as: UTF8.self))
}
