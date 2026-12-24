@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0bin" || exit /b 1
if not defined MODELS_DIR set "MODELS_DIR=%~dp0models"
if not defined PORT set "PORT=8080"
set "ORIG=%MODELS_DIR%/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf"
set "HOT=%MODELS_DIR%/luce-hot/LuceQwen4-35B-Fast-Hot80s2-UD-Q4_K_XL-00001-of-00002.gguf"
set "MMPROJ=%MODELS_DIR%/qwen4/mmproj-Qwen4-35B-A3B-Q8_0.gguf"
if not exist "%MMPROJ%" goto missing
if exist "%HOT%" goto run
if not exist "%ORIG%" goto missing
if not exist "%ORIG:00001-of=00002-of%" goto missing
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Prepare-Model.ps1" -Source "%ORIG%" -Target "%HOT%"
if errorlevel 1 goto failed
:run
set "ROCBLAS_TENSILE_LIBPATH=%CD%\rocblas\library"
set "GPU_ENABLE_PAL=0"
set "GPU_FORCE_BLIT_COPY_SIZE=256"
set "GGML_SCHED_WEIGHT_RING=3"
set "GGML_OP_OFFLOAD_MIN_BATCH=128"
set "LLAMA_HOT_SWAPS=32"
echo Local rewrite server on 127.0.0.1 port %PORT%. Press Ctrl+C to stop.
"%~dp0bin\llama-server.exe" --host 127.0.0.1 --port %PORT% --n-gpu-layers 99 --threads 6 --flash-attn on --parallel 1 --jinja --model "%HOT%" --mmproj "%MMPROJ%" --n-cpu-moe 40 --override-tensor ffn_hot_map=CPU --ctx-size 131072 --cache-type-k q8_0 --cache-type-v q8_0 --batch-size 2048 --ubatch-size 2048 --load-mode dio --checkpoint-min-step 2048 --reasoning-preserve --reasoning-budget 3000 --reasoning-budget-message "Thinking budget used up. Give the final answer or make the next tool call now. Do not re-read files." --cache-type-k-draft q8_0 --cache-type-v-draft q8_0 --cache-ram 0 --ctx-checkpoints 0 --spec-type ngram-simple,ngram-mod --spec-draft-n-max 2 --spec-ngram-simple-size-n 24 --spec-ngram-simple-size-m 64
if errorlevel 1 pause
exit /b
:missing
echo Missing model files. See README.txt.
pause
exit /b 1
:failed
echo The model was not prepared. See the message above.
pause
exit /b 1
