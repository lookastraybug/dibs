import Foundation
import MLX

/// Writes a copy of the model with its large tables in 8 or 4 bits instead of 16.
public func shrink(_ source: URL, to target: URL, bits: Int) throws {
    var weights = try loadArrays(url: source.appending(path: "model.safetensors"))
    for (name, table) in weights where name.hasSuffix(".weight") && table.ndim == 2 && table.dim(0) > 4 && !name.contains("embed_positions") {
        let small = quantized(table, groupSize: Size.group, bits: bits)
        let base = name.dropLast(".weight".count)
        weights[name] = small.wq
        weights["\(base).scales"] = small.scales
        weights["\(base).offsets"] = small.biases
    }
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    try save(arrays: weights, url: target.appending(path: "model.safetensors"))
    let words = target.appending(path: "vocab.json")
    if !FileManager.default.fileExists(atPath: words.path) {
        try FileManager.default.copyItem(at: source.appending(path: "vocab.json"), to: words)
    }
}
