#!/bin/sh
# Writes THIRD_PARTY_NOTICES.md: credit for the models Dibs downloads and the license of every package built into it.
# Run it after a dependency changes. It reads the packages from the last build, so use the same SCRATCH as app/build.sh.
set -e
cd "$(dirname "$0")/.."
C="${SCRATCH:-.build}/checkouts"
A="${SCRATCH:-.build}/artifacts"
[ -d "$C/mlx-swift" ] && [ -d "$C/FluidAudio" ] && [ -f "$A/sparkle/Sparkle/LICENSE" ] || { echo "No packages in $C. Run app/build.sh first, with the same SCRATCH." >&2; exit 1; }

version() {  # The version Package.resolved pins for a package.
    i=0
    while id=$(plutil -extract "pins.$i.identity" raw Package.resolved 2>/dev/null); do
        [ "$id" = "$1" ] && { plutil -extract "pins.$i.state.version" raw Package.resolved; return; }
        i=$((i + 1))
    done
}

package() {  # name, version, address, license file
    printf '\n### %s%s\n\n%s\n\n```text\n' "$1" "${2:+ $2}" "$3"
    cat "$4"
    printf '\n```\n'
}

{
cat <<'EOF'
# Third-party notices

Dibs is built with the packages below and downloads the speech models below on first launch. Thank you to everyone who made them.

## Models

The models are not part of the app. Dibs downloads them from Hugging Face on first launch and keeps them in `~/Library/Application Support/Dibs`.

| Model | Made by | License | Changes |
| --- | --- | --- | --- |
| [DiCoW v3.3](https://huggingface.co/BUT-FIT/DiCoW_v3_3) | [BUT Speech@FIT](https://github.com/BUTSpeechFIT), from [Whisper large-v3-turbo](https://huggingface.co/openai/whisper-large-v3-turbo) by OpenAI | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | None |
| [DiCoW v3.3, 8-bit, for MLX](https://huggingface.co/aryabhushan/dibs-dicow-8bit) | BUT Speech@FIT | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Converted to MLX and quantized to 8 bits for Dibs |
| [Parakeet TDT 0.6B v3](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml) | [NVIDIA](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Converted to Core ML by Fluid Inference |
| [LS-EEND](https://huggingface.co/FluidInference/ls-eend-coreml) | Di Liang and Xiaofei Li, Westlake University ([FS-EEND](https://github.com/Audio-WestlakeU/FS-EEND)) | MIT | Converted to Core ML by GradientDescent2718, hosted by Fluid Inference |
| [WeSpeaker ResNet34-LM](https://huggingface.co/FluidInference/speaker-diarization-coreml) | [WeSpeaker](https://github.com/wenet-e2e/wespeaker) and [pyannote](https://huggingface.co/pyannote/wespeaker-voxceleb-resnet34-LM) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Converted to Core ML and stored in 8 bits by Fluid Inference |
| [pyannote segmentation 3.0](https://huggingface.co/FluidInference/speaker-diarization-coreml) | [pyannote](https://huggingface.co/pyannote/segmentation-3.0), CNRS | MIT | Converted to Core ML by Fluid Inference |
| [Silero VAD](https://huggingface.co/FluidInference/silero-vad-coreml) | [Silero](https://github.com/snakers4/silero-vad) | MIT | Converted to Core ML by Fluid Inference |

The models are provided as they are, without warranties, as their licenses say.

## Packages
EOF
package "FluidAudio" "$(version fluidaudio)" "https://github.com/FluidInference/FluidAudio" "$C/FluidAudio/LICENSE"
package "fastcluster, inside FluidAudio" "" "https://danifold.net/fastcluster.html" "$C/FluidAudio/ThirdPartyLicenses/fastcluster-LICENSE.md"
package "VBx, inside FluidAudio" "" "https://github.com/BUTSpeechFIT/VBx" "$C/FluidAudio/ThirdPartyLicenses/vbx-LICENSE.md"
package "MLX Swift" "$(version mlx-swift)" "https://github.com/ml-explore/mlx-swift" "$C/mlx-swift/LICENSE"
package "MLX, inside MLX Swift" "" "https://github.com/ml-explore/mlx" "$C/mlx-swift/Source/Cmlx/mlx/LICENSE"
package "MLX C, inside MLX Swift" "" "https://github.com/ml-explore/mlx-c" "$C/mlx-swift/Source/Cmlx/mlx-c/LICENSE"
package "metal-cpp, inside MLX Swift" "" "https://developer.apple.com/metal/cpp/" "$C/mlx-swift/Source/Cmlx/metal-cpp/LICENSE.txt"
package "{fmt}, inside MLX Swift" "" "https://github.com/fmtlib/fmt" "$C/mlx-swift/Source/Cmlx/fmt/LICENSE"
package "JSON for Modern C++, inside MLX Swift" "" "https://github.com/nlohmann/json" "$C/mlx-swift/Source/Cmlx/json/LICENSE.MIT"
package "Sparkle" "$(version sparkle)" "https://sparkle-project.org" "$A/sparkle/Sparkle/LICENSE"
package "Swift Numerics" "$(version swift-numerics)" "https://github.com/apple/swift-numerics" "$C/swift-numerics/LICENSE.txt"
} > THIRD_PARTY_NOTICES.md
echo THIRD_PARTY_NOTICES.md
