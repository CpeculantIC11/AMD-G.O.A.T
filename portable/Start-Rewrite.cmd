@echo off
setlocal DisableDelayedExpansion
cd /d "%~dp0bin" || exit /b 1
if not defined MODELS_DIR set "MODELS_DIR=%~dp0models"
set "GOAT_PLE_LRU=0"
set "GOAT_ADAPTIVE_MTP=0"
set "LLAMA_MOE_CACHE_WARMUP=1"
set "ROCBLAS_TENSILE_LIBPATH=%CD%\rocblas\library"
if not exist "%MODELS_DIR%/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf" goto missing
if not exist "%MODELS_DIR%/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00002-of-00002.gguf" goto missing
if not exist "%MODELS_DIR%/qwen4/mmproj-Qwen4-35B-A3B-Q8_0.gguf" goto missing
echo Local rewrite server on 127.0.0.1 port 8080. Press Ctrl+C to stop.
llama-server.exe --host 127.0.0.1 --port 8080 --n-gpu-layers 99 --threads 6 --flash-attn on --parallel 1 --jinja --model "%MODELS_DIR%/luce/LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf" --mmproj "%MODELS_DIR%/qwen4/mmproj-Qwen4-35B-A3B-Q8_0.gguf" --n-cpu-moe 28 --ctx-size 131072 --cache-type-k q8_0 --cache-type-v q8_0 --batch-size 2048 --ubatch-size 2048 --load-mode dio --cache-ram 0 --ctx-checkpoints 0 --checkpoint-min-step 2048 --reasoning-preserve --reasoning-budget 3000 --reasoning-budget-message "Thinking budget used up. Make the next tool call now. Do not re-read files or restate rules." --spec-type ngram-simple,ngram-mod --spec-draft-n-max 2 --cache-type-k-draft q8_0 --cache-type-v-draft q8_0 --spec-ngram-simple-size-n 24 --spec-ngram-simple-size-m 64
if errorlevel 1 pause
exit /b
:missing
echo Missing model files. See README.txt.
pause
exit /b 1
