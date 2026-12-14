import Foundation
import MLX
import MLXFast
import MLXNN

/// The sizes of Whisper large-v3 turbo, which DiCoW v3.3 is built on.
enum Size {
    static let heads = 20
    static let encoderLayers = 32
    static let decoderLayers = 4
    static let width = 1280
    /// Encoder steps in one 30 s window, 50 a second.
    static let steps = 1500
    /// Mel frames in one window, 100 a second.
    static let frames = 2 * steps
    static let longestText = 448
    /// How many weights share one scale when stored in fewer bits.
    static let group = 64
}

/// Whisper with one addition: before every encoder layer, each moment in time is scaled and shifted by whoever is
/// speaking then. There are four cases: silence, me, others, and both.
struct Network {
    let weights: [String: MLXArray]

    private func weight(_ name: String) -> MLXArray {
        guard let found = weights[name] else { fatalError("Missing \(name). Convert the model again.") }
        return found
    }

    private func linear(_ x: MLXArray, _ name: String) -> MLXArray {
        let product = times(x, name)
        return weights["\(name).bias"].map { product + $0 } ?? product
    }

    /// `x` times a table of weights, which may be stored in fewer bits.
    private func times(_ x: MLXArray, _ name: String) -> MLXArray {
        let table = weight("\(name).weight")
        guard let scales = weights["\(name).scales"] else { return matmul(x, table.T) }
        return quantizedMM(
            x, table, scales: scales, biases: weights["\(name).offsets"], transpose: true,
            groupSize: Size.group, bits: bits(table, scales))
    }

    private func bits(_ table: MLXArray, _ scales: MLXArray) -> Int { table.dim(1) * 32 / (scales.dim(1) * Size.group) }

    private func rows(_ tokens: MLXArray, _ name: String) -> MLXArray {
        let table = weight("\(name).weight")
        guard let scales = weights["\(name).scales"] else { return table[tokens] }
        return dequantized(
            table[tokens], scales: scales[tokens], biases: weights["\(name).offsets"].map { $0[tokens] },
            groupSize: Size.group, bits: bits(table, scales))
    }

    private func norm(_ x: MLXArray, _ name: String) -> MLXArray {
        MLXFast.layerNorm(x, weight: weight("\(name).weight"), bias: weight("\(name).bias"), eps: 1e-5)
    }

    private func heads(_ x: MLXArray) -> MLXArray {
        x.reshaped(x.dim(0), x.dim(1), Size.heads, -1).transposed(0, 2, 1, 3)
    }

    private func attend(_ queries: MLXArray, _ keys: MLXArray, _ values: MLXArray, isCausal: Bool, _ name: String) -> MLXArray {
        let scale = 1 / Float(Size.width / Size.heads).squareRoot()
        let result = MLXFast.scaledDotProductAttention(
            queries: queries, keys: keys, values: values, scale: scale, mask: isCausal ? .causal : .none)
        return linear(result.transposed(0, 2, 1, 3).reshaped(result.dim(0), result.dim(2), -1), "\(name).out_proj")
    }

    private func feedForward(_ x: MLXArray, _ name: String) -> MLXArray {
        x + linear(gelu(linear(norm(x, "\(name).final_layer_norm"), "\(name).fc1")), "\(name).fc2")
    }

    /// `speakers` has one row per moment and a column for each of the four cases.
    private func condition(_ x: MLXArray, _ speakers: MLXArray, _ name: String) -> MLXArray {
        var result = MLXArray.zeros(like: x)
        for (column, kind) in ["silence", "target", "non_target", "overlap"].enumerated() {
            let scaled = x * weight("\(name).\(kind)_linear.weight") + weight("\(name).\(kind)_linear.bias")
            result = result + scaled * speakers[0..., column..<(column + 1)]
        }
        return result
    }

    /// `mel` is 1 x 3000 x 128. Returns 1 x 1500 x 1280.
    func encode(_ mel: MLXArray, speakers: MLXArray) -> MLXArray {
        let name = "model.encoder"
        var x = gelu(conv1d(mel, weight("\(name).conv1.weight"), padding: 1) + weight("\(name).conv1.bias"))
        x = gelu(conv1d(x, weight("\(name).conv2.weight"), stride: 2, padding: 1) + weight("\(name).conv2.bias"))
        x = condition(x, speakers, "\(name).initial_fddt") + weight("\(name).embed_positions.weight")
        for index in 0..<Size.encoderLayers {
            let layer = "\(name).layers.\(index)", attention = "\(layer).self_attn"
            x = condition(x, speakers, "\(name).fddts.\(index)")
            let y = norm(x, "\(layer).self_attn_layer_norm")
            x = x + attend(
                heads(linear(y, "\(attention).q_proj")), heads(linear(y, "\(attention).k_proj")),
                heads(linear(y, "\(attention).v_proj")), isCausal: false, attention)
            x = feedForward(x, layer)
        }
        return norm(x, "\(name).layer_norm")
    }

    /// What the decoder remembers between words.
    struct Spoken {
        fileprivate var said: [(keys: MLXArray, values: MLXArray)?]
        fileprivate let heard: [(keys: MLXArray, values: MLXArray)]
        fileprivate(set) var length = 0
        var arrays: [MLXArray] { said.compactMap { $0 }.flatMap { [$0.keys, $0.values] } }
    }

    func memory(of encoded: MLXArray) -> Spoken {
        Spoken(said: .init(repeating: nil, count: Size.decoderLayers), heard: (0..<Size.decoderLayers).map {
            let name = "model.decoder.layers.\($0).encoder_attn"
            return (heads(linear(encoded, "\(name).k_proj")), heads(linear(encoded, "\(name).v_proj")))
        })
    }

    /// Scores every token as the next one.
    func decode(_ tokens: [Int32], _ memory: inout Spoken) -> MLXArray {
        let name = "model.decoder"
        let positions = weight("\(name).embed_positions.weight")[memory.length..<(memory.length + tokens.count)]
        var x = (rows(MLXArray(tokens), "\(name).embed_tokens") + positions).expandedDimensions(axis: 0)
        for index in 0..<Size.decoderLayers {
            let layer = "\(name).layers.\(index)"
            var y = norm(x, "\(layer).self_attn_layer_norm")
            var keys = heads(linear(y, "\(layer).self_attn.k_proj")), values = heads(linear(y, "\(layer).self_attn.v_proj"))
            if let before = memory.said[index] {
                keys = concatenated([before.keys, keys], axis: 2)
                values = concatenated([before.values, values], axis: 2)
            }
            memory.said[index] = (keys, values)
            x = x + attend(
                heads(linear(y, "\(layer).self_attn.q_proj")), keys, values, isCausal: tokens.count > 1, "\(layer).self_attn")
            y = norm(x, "\(layer).encoder_attn_layer_norm")
            let heard = memory.heard[index]
            x = x + attend(heads(linear(y, "\(layer).encoder_attn.q_proj")), heard.keys, heard.values, isCausal: false, "\(layer).encoder_attn")
            x = feedForward(x, layer)
        }
        memory.length += tokens.count
        return times(norm(x, "\(name).layer_norm")[0, -1].expandedDimensions(axis: 0), "\(name).embed_tokens")[0]
    }
}

/// The picture of the sound that Whisper reads: loudness in 128 pitch bands, 100 times a second.
/// Same steps and numbers as the Python version.
func mel(_ samples: [Float], filters: MLXArray) -> MLXArray {
    let size = 400, hop = 160
    let mirrored = Array(samples[1...(size / 2)].reversed()) + samples + Array(samples.suffix(size / 2 + 1).dropLast().reversed())
    let count = samples.count / hop
    let frames = asStrided(MLXArray(mirrored), [count, size], strides: [hop, 1])
    let window = MLXArray((0..<size).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / Double(size))) })
    let power = square(abs(rfft(frames * window, axis: -1)))
    let bands = log10(maximum(matmul(power, filters), MLXArray(Float(1e-10))))
    return (maximum(bands, bands.max() - 8) + 4) / 4
}
