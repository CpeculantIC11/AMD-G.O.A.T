#!/bin/bash
# Preset L8 as a plain llama-server command line (same flags as luce_l8.ini).
# usage: MODELS_DIR=~/models ROCM_DIR=~/rocm-10.4.0a20261212 ./run_server_l8.sh <build dir with bin/> [port]
set -euo pipefail
B=${1:?usage: run_server_l8.sh <build dir> [port]}; PORT=${2:-8080}
: "${MODELS_DIR:?set MODELS_DIR}"
[ -n "${ROCM_DIR:-}" ] && export LD_LIBRARY_PATH="$ROCM_DIR/lib:$ROCM_DIR/llvm/lib:${LD_LIBRARY_PATH:-}"
exec "$B/bin/llama-server" -m "$MODELS_DIR/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf" \
  --mmproj "$MODELS_DIR/qwen4/mmproj-Qwen4-35B-A3B-Q8_0.gguf" -ngl 99 -t 6 -fa on -np 1 --jinja \
  -ncmoe 30 -c 131072 -ctk q8_0 -ctv q8_0 -b 2048 -ub 2048 -lm dio \
  -cram 2048 -ctxcp 16 -cms 2048 --reasoning-preserve --reasoning-budget 3000 \
  --reasoning-budget-message "Thinking budget used up. Make the next tool call now. Do not re-read files or restate rules." \
  --spec-type draft-mtp,ngram-mod --spec-draft-n-max 2 -ctkd q8_0 -ctvd q8_0 \
  --host 127.0.0.1 --port "$PORT"
