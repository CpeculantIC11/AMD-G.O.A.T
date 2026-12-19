# Native build of llama.cpp for gfx1030

Prebuilt ROCm packages of llama.cpp (official releases, lemonade-sdk/llamacpp-rocm) are built with
`GGML_NATIVE=OFF`. Their `ggml-cpu` has no AVX2, FMA, F16C or BMI2. With a 35B MoE model on a 16 GB card,
part of the experts runs on the CPU, so that CPU code matters. In `llama-bench` a native build makes generation 40% faster
at the same commit (on a full server request the step is only 5% shorter). See [docs/benchmarks.md](../docs/benchmarks.md).

## Versions used

| | Windows | Linux |
|---|---|---|
| llama.cpp | `e3473aa5c` (build 13219) and tag `b13502` (`fc811bad2`) | `e3473aa5c` (build 13219) |
| ROCm | TheRock nightly `10.4.0a20261212`, gfx103X | same version, Linux tarball |
| Compiler | clang 24 from that ROCm | clang 24 from that ROCm |
| Host toolchain | VS 2022 Build Tools, MSVC 14.44, Windows SDK 10.0.26100 | Ubuntu 24.04, gcc 13.3, cmake 3.28 |
| cmake / ninja | cmake 4.x, ninja | cmake 3.28, ninja |

`10.4.0a20261212` is the same ROCm version that lemonade b1406 ships, so the only difference from that package is the build flags.

## Windows

1. **Install VS 2022 Build Tools.** Choose the "Desktop development with C++" workload: MSVC v143 (14.44) and the Windows 11 SDK.
   Do not use the MSVC from VS 2026, because HIP fails to compile with it (llama.cpp issue #22570).
2. **Install cmake and ninja** and put them on `PATH`.
3. **Download and extract ROCm.** Get
   `https://nightly.repo.amd.com/rocm/core/tarball/therock-dist-windows-gfx103X-all-10.4.0a20261212.tar.gz`
   (sha256 `9975a085282f108a81c9f574efd76886e32206e80f8593c00272088a01dff17b`) and extract it, for example to `%ROCM_DIR%`.
4. **Build:**
   ```bat
   git clone https://github.com/ggml-org/llama.cpp && cd llama.cpp && git checkout b13502 && cd ..
   set ROCM_DIR=C:\rocm\10.4.0a20261212
   set VCVARS=C:\BuildTools\VC\Auxiliary\Build\vcvars64.bat
   build\windows\build_native.bat llama.cpp build-b13502 llama-b13502-native
   ```
   The third argument is the package folder. It gets the binaries, the ROCm runtime DLLs and `rocblas\library`.

## Linux

```bash
sudo apt install build-essential cmake ninja-build git
# TheRock tarball for Linux gfx103X, same version 10.4.0a20261212, extracted without sudo
export ROCM_DIR=$HOME/rocm-10.4.0a20261212
build/linux/build_native.sh llama.cpp build-native
```

The cmake flags are the ones used for the Linux numbers. The script itself was rewritten for publishing
and has not been run again since then.

## Checks after the build

1. **Version.** `llama-bench --version` prints the expected build and commit.
2. **CPU features.** `llama-bench -v` (or `llama-server -lv 4`) prints a `system_info` line. Its CPU part
   must contain `SSE3 = 1 | SSSE3 = 1 | AVX = 1 | AVX2 = 1 | F16C = 1 | FMA = 1 | BMI2 = 1`.
   A non-native build shows only `LLAMAFILE` and `REPACK`.
3. **One backend.** Only `ROCm0` is listed. Run the binaries from the package folder, so that DLLs
   from another llama.cpp install (Vulkan, CPU) are not loaded by mistake.

A native build is tuned to the CPU it was built on. Build it on the machine that will run it.
