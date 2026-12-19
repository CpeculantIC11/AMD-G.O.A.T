# Credits

This repo only holds scripts, settings and measurements. The work underneath is by these projects:

| project | used for | license |
|---|---|---|
| [llama.cpp / ggml](https://github.com/ggml-org/llama.cpp) (ggml-org) | inference engine, llama-server, llama-bench, llama-perplexity. Its docs and `gguf_new_metadata.py` are the text of the test prompts (generated, not copied here) | MIT |
| [lemonade-sdk/llamacpp-rocm](https://github.com/lemonade-sdk/llamacpp-rocm) | the prebuilt ROCm build we compared against; our cmake flags start from their workflow | MIT |
| [ROCm / TheRock](https://github.com/ROCm/TheRock) (AMD) | HIP runtime, compiler (clang), rocBLAS, hipBLAS/hipBLASLt for gfx103X | open-source, several licenses (see the ROCm distribution) |
| Qwen4-35B-A3B (Qwen team) | base model | Apache-2.0 |
| LuceQwen4-35B-Fast | the model measured here (fine-tune of Qwen4-35B-A3B) | see its model card |
| [Unsloth](https://huggingface.co/unsloth) | UD-Q4_K_XL quantization and imatrix of the model files | see the model card |
| Microsoft Visual Studio 2022 Build Tools, Windows SDK | host compiler and libraries on Windows | Microsoft license terms |
| CMake, Ninja | build system | BSD-3-Clause, Apache-2.0 |

No code from these projects is included in this repo. Model files and binaries must be downloaded from their sources.
