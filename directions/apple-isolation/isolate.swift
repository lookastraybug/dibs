// Runs Apple's built-in Sound Isolation effect over a recording.
//   swiftc -O directions/apple-isolation/isolate.swift -o bench/runs/isolate
//   bench/runs/isolate <in> <out.wav> <0 high quality voice | 1 voice>
import AVFoundation

let arguments = CommandLine.arguments
let file = try AVAudioFile(forReading: URL(fileURLWithPath: arguments[1]))
let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
let effect = AVAudioUnitEffect(audioComponentDescription: AudioComponentDescription(
    componentType: kAudioUnitType_Effect, componentSubType: kAudioUnitSubType_AUSoundIsolation,
    componentManufacturer: kAudioUnitManufacturer_Apple, componentFlags: 0, componentFlagsMask: 0))
let engine = AVAudioEngine()
let player = AVAudioPlayerNode()
try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
engine.attach(player)
engine.attach(effect)
engine.connect(player, to: effect, format: file.processingFormat.sampleRate == 48_000 ? file.processingFormat : format)
engine.connect(effect, to: engine.mainMixerNode, format: format)
for (id, value) in [(kAUSoundIsolationParam_WetDryMixPercent, 100), (kAUSoundIsolationParam_SoundToIsolate, Float(arguments[3])!)] {
    let status = AudioUnitSetParameter(effect.audioUnit, AudioUnitParameterID(id), kAudioUnitScope_Global, 0, value, 0)
    guard status == noErr else { fatalError("parameter \(id): \(status)") }
}
try engine.start()
player.scheduleFile(file, at: nil)
player.play()
let length = AVAudioFramePosition(Double(file.length) * 48_000 / file.processingFormat.sampleRate)
let output = try AVAudioFile(forWriting: URL(fileURLWithPath: arguments[2]), settings: [
    AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 1,
    AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false], commonFormat: .pcmFormatFloat32, interleaved: false)
let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096)!
while engine.manualRenderingSampleTime < length {
    let frames = AVAudioFrameCount(min(4096, length - engine.manualRenderingSampleTime))
    guard try engine.renderOffline(frames, to: buffer) == .success else { fatalError("render failed") }
    try output.write(from: buffer)
}
output.close()
