import Foundation
import MLX

/// Turns the checkpoint DiCoW's makers publish into a folder `Recognizer` can read: half the bits, and without the parts
/// it does not use.
public func convert(_ checkpoint: URL, words: URL, to target: URL) throws {
    // Only used for a second way of reading text, which is switched off.
    let unused = ["model.encoder.lm_head", "model.encoder.additional_self_attention_layer", "model.encoder.subsample_conv"]
    var source = try loadArrays(url: checkpoint)
    var weights = ["mel_filters": pitchBands()]
    for name in source.keys.sorted() {
        guard let table = source.removeValue(forKey: name), !unused.contains(where: name.hasPrefix) else { continue }
        let half = table.asType(.float16)
        let ready = contiguous(table.ndim == 3 ? half.transposed(0, 2, 1) : half)
        eval(ready)  // One at a time, so the full-size numbers are not all in memory.
        weights[name] = ready
    }
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    try save(arrays: weights, url: target.appending(path: "model.safetensors"))
    try FileManager.default.copyItem(at: words, to: target.appending(path: "vocab.json"))
}

/// How much each of the 201 frequencies up to 8 kHz counts for each of Whisper's 128 pitch bands.
/// The bands are evenly spaced up to 1 kHz and get wider above that.
func pitchBands() -> MLXArray {
    let frequencies = 201, bands = 128
    let step = log(6.4) / 27, top = 15 + log(8.0) / step
    let edges = (0..<(bands + 2)).map { index in
        let pitch = top * Double(index) / Double(bands + 1)
        return pitch < 15 ? pitch * 200 / 3 : 1000 * exp((pitch - 15) * step)
    }
    var table: [Float] = []
    for index in 0..<frequencies {
        let frequency = 8000 * Double(index) / Double(frequencies - 1)
        for band in 0..<bands {
            let (low, middle, high) = (edges[band], edges[band + 1], edges[band + 2])
            let height = min((frequency - low) / (middle - low), (high - frequency) / (high - middle))
            table.append(Float(max(0, height) * 2 / (high - low)))
        }
    }
    return MLXArray(table, [frequencies, bands])
}
