#!/bin/bash
# Native ROCm (HIP) build of llama.cpp for RX 6800 / 6800 XT / 6900 XT (gfx1030) on Linux.
# The CPU part is compiled with GGML_NATIVE=ON (-march=native: AVX2/FMA/F16C/BMI2 on a Zen 3 CPU).
#
# usage:  ROCM_DIR=~/rocm-10.4.0a20261212 ./build_native.sh <llama.cpp source dir> <build dir>
# needs:  sudo apt install build-essential cmake ninja-build git   (tested: Ubuntu 24.04, cmake 3.28, gcc 13.3)
#         ROCM_DIR = extracted TheRock ROCm tarball for gfx103X (no sudo needed, see README.md)
# run:    LD_LIBRARY_PATH=$ROCM_DIR/lib:$ROCM_DIR/llvm/lib <build dir>/bin/llama-server ...
set -euo pipefail
SRC=${1:?usage: build_native.sh <src> <build>}
BLD=${2:?usage: build_native.sh <src> <build>}
: "${ROCM_DIR:?set ROCM_DIR to the extracted ROCm folder}"
export HIP_PATH=$ROCM_DIR HIP_PLATFORM=amd
export PATH=$ROCM_DIR/lib/llvm/bin:$ROCM_DIR/bin:$PATH
export LD_LIBRARY_PATH=$ROCM_DIR/lib:$ROCM_DIR/llvm/lib:${LD_LIBRARY_PATH:-}
# Flags of the lemonade-sdk/llamacpp-rocm workflow with two changes: GGML_NATIVE=ON and only gfx1030.
# Do NOT add -DCMAKE_CROSSCOMPILING / -DCMAKE_SYSTEM_NAME: in cross mode ggml silently turns GGML_NATIVE off.
cmake -S "$SRC" -B "$BLD" -G Ninja \
  -DCMAKE_C_COMPILER="$ROCM_DIR/lib/llvm/bin/clang" \
  -DCMAKE_CXX_COMPILER="$ROCM_DIR/lib/llvm/bin/clang++" \
  -DCMAKE_BUILD_TYPE=Release \
  -DGPU_TARGETS=gfx1030 \
  -DBUILD_SHARED_LIBS=ON \
  -DLLAMA_BUILD_TESTS=OFF \
  -DGGML_HIP=ON \
  -DGGML_OPENMP=OFF \
  -DGGML_CUDA_FORCE_CUBLAS=OFF \
  -DGGML_RPC=ON \
  -DGGML_HIP_ROCWMMA_FATTN=OFF \
  -DLLAMA_BUILD_BORINGSSL=ON \
  -DGGML_NATIVE=ON \
  -DGGML_STATIC=OFF
cmake --build "$BLD" -j "$(nproc)"
"$BLD/bin/llama-bench" --version
