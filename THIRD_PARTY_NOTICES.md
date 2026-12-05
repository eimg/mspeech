# MSpeech credits and third-party notices

| Resource | Attribution, use and terms |
| --- | --- |
| Burmese speech recognition | **freococo**, author of the [Myanmar ASR model](https://huggingface.co/freococo/myanmar_asr/tree/e40d48e354f6ee1b8e15e4fc513cfba7d624e80a). The author releases the weights, code and configuration under Apache License 2.0. The model card acknowledges the original speakers and data contributors. |
| ONNX model and vocabulary | **thura2**, author of the [ONNX export](https://huggingface.co/thura2/freococo-myanmar-asr-onnx/tree/e5041e673745d9fcd62872710820c22d8ccb9307). MSpeech bundles the export and vocabulary unchanged. Both are labeled Apache-2.0. [Full Apache License 2.0](Resources/Model-LICENSE.txt) |
| ONNX Runtime 1.24.2 | **Microsoft Corporation** and contributors. MSpeech links the iOS runtime and uses its headers. [Official release package](https://www.nuget.org/packages/Microsoft.ML.OnnxRuntime/1.24.2) · [MIT license](Resources/Runtime-LICENSE.txt) · [Bundled dependency notices](Resources/Runtime-Notices.txt) |
| Nara SAR | [Nara contributors](https://huggingface.co/YeeNyunn/nara-sar), based on Meta omniASR-CTC-300M. MSpeech downloads the unchanged INT8 graph, character map and language model. The native decoder and preprocessing port use Apache-2.0. [Full notices](Resources/Nara-NOTICE.txt) |
| Raj refinement | [Raj 0.6B](https://huggingface.co/aungzaythant/Raj-0.6B) by Aung Zay Thant, based on Qwen3-ASR-0.6B by Alibaba Cloud. The optional downloaded Q8 decoder and audio encoder use Apache 2.0. [Author’s notice](Resources/Raj-NOTICE.txt) |
| Raj inference runtime | [llama.cpp and ggml](https://github.com/ggml-org/llama.cpp/tree/fb34fc262c1b43f1832c7472429fb2247d650493). [Runtime licenses](Resources/RajRuntime-LICENSE.txt) |
| MBoard-derived artwork | **MBoard contributors**. The MSpeech icon adapts MBoard’s “m” and adds a soundwave. [MBoard](https://github.com/eimg/mboard) · [Original MBoard MIT notice](Resources/MBoard-LICENSE.txt) |

Optional downloads are pinned in [ModelAssets.swift](App/ModelAssets.swift). Build-time URLs and checksums are in [the asset setup script](Scripts/prepare-assets.sh). Freococo and both runtimes are bundled in the installed app. Training recordings are not bundled. The upstream example recording is fetched separately for developer tests and is excluded from the public source tree and shipping app. The model license statement does not establish a separate grant covering that recording.

MSpeech’s original application code and documentation are copyright © 2026 MSpeech contributors and are released under the [MIT License](LICENSE). The licenses above apply to their respective resources.
