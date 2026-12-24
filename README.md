# AMD G.O.A.T

This repo is about running a 35B MoE coding model locally on a mid-range AMD gaming PC,
fast enough to drive a coding agent.

It contains what made the difference on this machine: a native ROCm build of llama.cpp, a tuned server preset,
the scripts used to measure it, and all the measured numbers.

**Not affiliated with AMD.** "AMD" and "Radeon" are trademarks of Advanced Micro Devices, Inc.

## v0.3.0 · 62% faster steady generation on hard tasks

[Download v0.3.1, Windows x64 · gfx1030](https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/download/v0.3.1/AMD-GOAT-v0.3.1-win64-gfx1030.zip) · [Setup](portable/README.txt) · [SHA-256](https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/download/v0.3.1/SHA256SUMS.txt)

RX 6800 XT 16 GB, Ryzen 5 5600, 32 GB RAM, 35B MoE model. Tokens per second:

| | v0.2.0 | v0.3.0 | Change |
|---|---:|---:|---:|
| **Hard questions, steady (90% of the time not slower)** | 31.2 | **50.7** | **+62%** |
| Hard questions, average | 39.0 | **66.1** | +69% |
| Hard questions, right answers | 22 / 32 | 22 / 32 | same |
| After 64k tokens of context, average | 48.3 | **79.3** | +64% |
| Editing a 78k-token file, average | 76.2 | **118.2** | +55% |

**Start.cmd** is for chat, code and agents, **Start-Rewrite.cmd** is for editing large files. The first start prepares a second model file, about 25 GB, once. v0.2.0 shipped only the file editing mode; in the other rows its server ran with our MTP profile.

[v0.3.1](https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/tag/v0.3.1) has the same server and speed. If the server stops while loading, its start file now resets the card and tries again by itself.

See [all numbers, method and limits](docs/v0.3.0.md) and the [source patch](build/hot-experts/goat-b13502.patch).

## v0.2.0 · File rewriting on RX 6800 XT

[Download Windows x64 · gfx1030](https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/download/v0.2.0/AMD-GOAT-v0.2.0-win64-gfx1030.zip) · [Setup](https://github.com/CpeculantIC11/AMD-G.O.A.T/blob/a55cd93/portable/README.txt) · [SHA-256](https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/download/v0.2.0/SHA256SUMS.txt)

Extract the ZIP, supply the two model shards and projector, then double-click **Start-Rewrite.cmd**. The local endpoint is `http://127.0.0.1:8080/v1`. The ZIP contains the server and ROCm runtime. Model weights are separate.

The [optional rewrite preset](configs/luce_rewrite.ini) averaged **110.17 s** on the cold L8 file edit, with **1016.59 prompt tokens/s** and **74.89 generated tokens/s**. On the same machine the single n-gram control took 115.17 s. Both generated the same text. These numbers describe editing a file already in the prompt. Writing new code is a separate workload.

The historical v0.1.0 result was 128.6 s with GPU limits. We replaced the PSU and restored factory GPU settings before the new series. The historical 15.51% index change includes hardware and cooling changes. It cannot predict a software upgrade on a stock GPU. On the same hardware it rose **6.08%** versus the single n-gram control. The original L8 preset remains available.

**v0.2.0 reference for future tests** — upgraded PSU, factory GPU settings, side panel removed. The packaged server reproduced the same L8 output in 120.45 s during ZIP compression and 119.93 s on a separate run (946.93 prompt tok/s and 66.69 output tok/s). The earlier three-run development result was faster. The cause remains unknown. Rerun the published ZIP alongside each candidate on the same hardware.

See [measurements, caveats and reproduction](docs/rewrite.md) for the three pairs, build patch and stability results.

## Original v0.1.0 hardware

| | |
|---|---|
| GPU | AMD Radeon RX 6800 XT, 16 GB (RDNA2, gfx1030) |
| CPU | AMD Ryzen 5 5600 (6 cores) |
| RAM | 32 GB DDR4-3600 |
| OS | Windows 11 (Linux tested too: same speed with the same build) |
| Power / tuning | **The card is deliberately limited** in AMD Adrenalin: max frequency 85%, voltage 95%, power limit −6%, because of a 650 W PSU. Resizable BAR is off. An unlimited card may be faster. |

## Original v0.1.0 numbers

The model is LuceQwen4-35B-Fast `UD-Q4_K_XL` (a Qwen4-35B-A3B MoE). The test is one agent step:
a 78k-token prompt and about 2,500 generated tokens, on llama-server.

| | read | generate | step |
|---|---:|---:|---:|
| Stock: official llama.cpp b13502 Vulkan release, defaults + `-c 131072` | 209 t/s | 25.0 t/s | 473.3 s |
| Prebuilt ROCm (lemonade b13219) + preset L8 | 612 t/s | 52.7 t/s | 175.0 s |
| **Native ROCm build b13502 + preset L8** | **861 t/s** | **66.3 t/s** | **128.6 s** |

**Stock → this repo: 3.7× faster. Prebuilt ROCm → native build: L8 step 175.0 → 128.6 s.**

| A real agent session ("rover" task) | read | generate | session time | tokens generated |
|---|---:|---:|---:|---:|
| lemonade b13219 | 297 t/s | 15.4 t/s | 23m42s | 12.9k |
| **native b13502** | **655 t/s** | **30.6 t/s** | **7m35s** | 8.8k |

Not all of the time gain is from the build: in the second run the model took a shorter path (8.8k vs 12.9k output
tokens, 37 vs 50 parts in the final model). Only the speeds (t/s) compare directly.

### Why it is faster

Measured step by step on the L8 server request (78k prompt):

| step | L8 step |
|---|---:|
| prebuilt ROCm (lemonade b13219) | 175.0 s |
| + native CPU code (`GGML_NATIVE=ON`), same commit b13219 | 166.1 s (−5%) |
| + newer llama.cpp b13502 | **128.6 s** (−23% more) |

1. **Newer llama.cpp (b13502): the main win on the server.** Prompt reading is 35–60% faster than b13219 on this card
   (server 631.6 → 861.1 t/s, `llama-bench` at 64k depth 610 → 976 t/s).
2. **Native CPU code.** Prebuilt ROCm packages are compiled with `GGML_NATIVE=OFF`, so their CPU backend has no
   AVX2/FMA, and 30 layers of experts run on the CPU. In `llama-bench` (64k depth, same commit) generation is
   +40% (15.38 → 21.42 t/s). On the real L8 request the gain is smaller (52.7 → 58.9 t/s generation, step −5%),
   because most of the step is prompt reading. Same answers, same perplexity.
3. **Preset L8.** It sets the expert split (`-ncmoe 30`), direct-I/O loading, a q8_0 KV cache, and MTP + n-gram speculative drafts.

All tables, including the Windows vs Linux comparison, perplexity and what made things slower, are in
[docs/benchmarks.md](docs/benchmarks.md).

## Reproduce v0.1.0 in 5 steps

1. **Install the tools.**
   - Windows: VS 2022 Build Tools (C++, MSVC 14.44), cmake, ninja, and ROCm 10.4.0a20261212 for gfx103X
     (TheRock **nightly build, not an official AMD release**; see `build/README.md`).
   - Linux: `build-essential cmake ninja-build git` and the same ROCm version.

   See [build/README.md](build/README.md).
2. **Build** llama.cpp at tag `b13502` with `GGML_NATIVE=ON` and `GPU_TARGETS=gfx1030`:
   ```bat
   build\windows\build_native.bat llama.cpp build-b13502 llama-b13502-native
   ```
   (Linux: `build/linux/build_native.sh llama.cpp build-native` — **not tested yet**, only the Windows script was run as published here.) Then check that `llama-bench -v` shows `AVX2 = 1 | FMA = 1`.
3. **Get the model.** [Lucebox/LuceQwen4-35B-Fast-GGUF](https://huggingface.co/Lucebox/LuceQwen4-35B-Fast-GGUF)
   on Hugging Face (based on Qwen/Qwen4-35B-A3B). License: Apache 2.0, as stated on the model page.
   You need the two `LuceQwen4-35B-Fast` UD-Q4_K_XL `.gguf` parts and
   `mmproj-Qwen4-35B-A3B-Q8_0.gguf`. Put them in `MODELS_DIR/luce/` and `MODELS_DIR/qwen4/`.
4. **Run the server** with the L8 preset:
   ```powershell
   $env:MODELS_DIR = 'C:\models'
   configs\run_server_l8.ps1 -BuildDir llama-b13502-native
   ```
   Or use router mode: run `python configs/render_ini.py`, then
   `llama-server --models-preset configs/luce_l8.local.ini --models-max 1`.
5. **Measure.**
   ```powershell
   python bench/make_prompts.py <llama.cpp checked out at e3473aa5c> bench/prompts
   bench\native_cmp.ps1 -Name mine -BuildDir llama-b13502-native -Mode server
   ```
   Compare your numbers with [docs/benchmarks.md](docs/benchmarks.md).

## Your card

Numbers from other cards are welcome, especially RDNA2/RDNA3 with 12–24 GB. See [bench/README.md](bench/README.md)
for what to run and what to send.

## Layout

```
build/     native build scripts for Windows and Linux, what to install
configs/   preset L8 (ini + plain command lines)
bench/     measurement scripts and prompt generator
docs/      benchmark tables
```

## License

MIT, see [LICENSE](LICENSE). The software this repo builds on is listed in [CREDITS.md](CREDITS.md).
