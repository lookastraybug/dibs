import Foundation

/// Who made the models and packages inside Dibs, shown in the About card in Settings. The full license texts are in
/// THIRD_PARTY_NOTICES.md, which the app carries too.
enum Credits {
    private static let markdown = """
        Made by [Arya Bhushan](https://aryabhushan.com)
        [dibs.straybug.com](https://dibs.straybug.com) · [Report a Problem](https://github.com/lookastraybug/dibs/issues)

        **Speech models**
        [DiCoW v3.3](https://huggingface.co/BUT-FIT/DiCoW_v3_3) by BUT Speech@FIT, from [Whisper large-v3-turbo](https://huggingface.co/openai/whisper-large-v3-turbo) by OpenAI (MIT). [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Converted to MLX and 8 bits](https://huggingface.co/aryabhushan/dibs-dicow-8bit) for Dibs by Arya Bhushan.
        [Parakeet TDT 0.6B v3](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) by NVIDIA. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Converted to Core ML by Fluid Inference.
        [WeSpeaker ResNet34-LM](https://huggingface.co/pyannote/wespeaker-voxceleb-resnet34-LM) by WeSpeaker and pyannote. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Converted to Core ML by Fluid Inference.
        [LS-EEND](https://github.com/Audio-WestlakeU/FS-EEND) by Di Liang and Xiaofei Li, Westlake University. MIT. Converted to Core ML by GradientDescent2718.
        [pyannote segmentation 3.0](https://huggingface.co/pyannote/segmentation-3.0) by pyannote, CNRS. MIT.
        [Silero VAD](https://github.com/snakers4/silero-vad) by Silero. MIT.

        **Packages**
        [FluidAudio](https://github.com/FluidInference/FluidAudio), Apache 2.0, with fastcluster (BSD) and VBx (Apache 2.0).
        [MLX Swift](https://github.com/ml-explore/mlx-swift), MLX and MLX C, MIT, with metal-cpp (Apache 2.0), {fmt} (MIT) and JSON for Modern C++ (MIT).
        [Sparkle](https://sparkle-project.org), MIT.
        [Swift Numerics](https://github.com/apple/swift-numerics), Apache 2.0.
        """

    static var text: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var text = (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
        if let notices = Bundle.main.url(forResource: "THIRD_PARTY_NOTICES", withExtension: "md") {
            var link = AttributedString("All license texts")
            link.link = notices
            text += AttributedString("\n\n") + link
        }
        return text
    }
}
