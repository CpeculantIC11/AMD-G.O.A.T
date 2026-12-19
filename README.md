# AMD G.O.A.T

This repo is about running a 35B MoE coding model locally on a mid-range AMD gaming PC,
fast enough to drive a coding agent.

It contains what made the difference on this machine: a native ROCm build of llama.cpp, a tuned server preset,
the scripts used to measure it, and all the measured numbers.

**Not affiliated with AMD.** "AMD" and "Radeon" are trademarks of Advanced Micro Devices, Inc.

## Hardware

| | |
|---|---|
| GPU | AMD Radeon RX 6800 XT, 16 GB (RDNA2, gfx1030) |
| CPU | AMD Ryzen 5 5600 (6 cores) |
| RAM | 32 GB DDR4-3600 |
| OS | Windows 11 (Linux tested too: same speed with the same build) |

## Main numbers

The model is LuceQwen4-35B-Fast `UD-Q4_K_XL` (a Qwen4-35B-A3B MoE). The test is one agent step:
a 78k-token prompt and about 2,500 generated tokens, on llama-server.

| | read | generate | step |
|---|---:|---:|---:|
| Stock: official llama.cpp b13502 Vulkan release, defaults + `-c 131072` | 209 t/s | 25.0 t/s | 473.3 s |
| Prebuilt ROCm (lemonade b13219) + preset L8 | 612 t/s | 52.7 t/s | 175.0 s |
| **Native ROCm build b13502 + preset L8** | **861 t/s** | **66.3 t/s** | **128.6 s** |

**Stock → this repo: 3.7× faster. Prebuilt ROCm → native build: L8 step 175.0 → 128.6 s.**

| A real agent session ("rover" task) | read | generate |
|---|---:|---:|
| lemonade b13219 | 297 t/s | 15.4 t/s |
| **native b13502** | **655 t/s** | **30.6 t/s** |

### Why it is faster

1. **Native CPU code.** Prebuilt ROCm packages are compiled with `GGML_NATIVE=OFF`, so their CPU backend has no
   AVX2/FMA. Here 30 layers of experts run on the CPU. Building with `GGML_NATIVE=ON` gives +40% generation
   at the same commit, with the same answers and the same perplexity.
2. **Newer llama.cpp.** b13502 reads prompts 35–60% faster than b13219 on this card (server and bench).
3. **Preset L8.** It sets the expert split (`-ncmoe 30`), direct-I/O loading, a q8_0 KV cache, and MTP + n-gram speculative drafts.

All tables, including the Windows vs Linux comparison, perplexity and what made things slower, are in
[docs/benchmarks.md](docs/benchmarks.md).

## Reproduce in 5 steps

1. **Install the tools.**
   - Windows: VS 2022 Build Tools (C++, MSVC 14.44), cmake, ninja, and the ROCm nightly
     TheRock ROCm 10.4.0a20261212 for gfx103X (see `build/README.md`).
   - Linux: `build-essential cmake ninja-build git` and the same ROCm version.

   See [build/README.md](build/README.md).
2. **Build** llama.cpp at tag `b13502` with `GGML_NATIVE=ON` and `GPU_TARGETS=gfx1030`:
   ```bat
   build\windows\build_native.bat llama.cpp build-b13502 llama-b13502-native
   ```
   (Linux: `build/linux/build_native.sh llama.cpp build-native`.) Then check that `llama-bench -v` shows `AVX2 = 1 | FMA = 1`.
3. **Get the model.** You need the two `LuceQwen4-35B-Fast` UD-Q4_K_XL `.gguf` parts and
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
