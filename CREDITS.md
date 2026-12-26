# Credits

This repo only holds scripts, settings and measurements. The work underneath is by these projects:

| project | used for | license |
|---|---|---|
| [llama.cpp / ggml](https://github.com/ggml-org/llama.cpp) (ggml-org) | inference engine, llama-server, llama-bench, llama-perplexity. Its docs and `gguf_new_metadata.py` are the text of the test prompts (generated, not copied here) | MIT |
| [lemonade-sdk/llamacpp-rocm](https://github.com/lemonade-sdk/llamacpp-rocm) | the prebuilt ROCm build we compared against; our cmake flags start from their workflow | MIT |
| [ROCm / TheRock](https://github.com/ROCm/TheRock) (AMD) | HIP runtime, compiler (clang), rocBLAS, hipBLAS/hipBLASLt for gfx103X | open-source, several licenses (see the ROCm distribution) |
| [Strata](https://github.com/Niko1221/Strata) | the idea of keeping the most used experts in VRAM and exchanging them by use (v0.3.0). Our own code | MIT |
| [Avalon](https://github.com/freriadoc/Avalon) | the idea of loading experts beside the computation (v0.3.0). Our own code | MIT |
| [llama.cpp #35431](https://github.com/ggml-org/llama.cpp/pull/35431) | faster prompt reading, included in the b13502 patch (v0.4.0) | MIT |
| Qwen4-35B-A3B (Qwen team) | base model | Apache-2.0 |
| [Lucebox/LuceQwen4-35B-Fast-GGUF](https://huggingface.co/Lucebox/LuceQwen4-35B-Fast-GGUF) | the model measured here (based on Qwen4-35B-A3B) | Apache-2.0 (per the model page) |
| Microsoft Visual Studio 2022 Build Tools, Windows SDK | host compiler and libraries on Windows | Microsoft license terms |
| CMake, Ninja | build system | BSD-3-Clause, Apache-2.0 |

No code from these projects is included in this repo. Model files and binaries must be downloaded from their sources.
