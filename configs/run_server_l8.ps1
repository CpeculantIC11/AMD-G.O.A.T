# Preset L8 as a plain llama-server command line (same flags as luce_l8.ini).
# usage: $env:MODELS_DIR='C:\models'; .\run_server_l8.ps1 -BuildDir <folder with llama-server.exe> [-Port 8080]
param([Parameter(Mandatory)][string]$BuildDir, [int]$Port = 8080)
if (-not $env:MODELS_DIR) { throw 'Set $env:MODELS_DIR' }
$M = Join-Path $env:MODELS_DIR 'luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf'
$MMPROJ = Join-Path $env:MODELS_DIR 'qwen4\mmproj-Qwen4-35B-A3B-Q8_0.gguf'
$msg = 'Thinking budget used up. Make the next tool call now. Do not re-read files or restate rules.'
Set-Location $BuildDir   # run from the build folder so only its DLLs are loaded
& .\llama-server.exe -m $M --mmproj $MMPROJ -ngl 99 -t 6 -fa on -np 1 --jinja `
  -ncmoe 30 -c 131072 -ctk q8_0 -ctv q8_0 -b 2048 -ub 2048 -lm dio `
  -cram 2048 -ctxcp 16 -cms 2048 --reasoning-preserve --reasoning-budget 3000 --reasoning-budget-message $msg `
  --spec-type draft-mtp,ngram-mod --spec-draft-n-max 2 -ctkd q8_0 -ctvd q8_0 `
  --host 127.0.0.1 --port $Port
