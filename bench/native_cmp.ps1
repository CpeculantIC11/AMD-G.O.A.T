# Windows: measure one llama.cpp build with the published settings.
# usage:
#   $env:MODELS_DIR = 'C:\models'
#   .\native_cmp.ps1 -Name <tag> -BuildDir <folder with llama-bench.exe> -Mode bench|server [-Extra "<more flags>"] [-Req prompts\req_l8.json]
# bench : llama-bench, pp2048 + tg128 at depth 64k; "round" = 2000/pp + 500/tg (seconds for a typical agent step)
# server: preset L8 on port 18095, one request (req_l8.json from make_prompts.py), prints the server timings
# One llama process at a time. The script runs the binaries from -BuildDir, so only that build's DLLs load;
# the loaded modules are written to the log so you can check it.
param([Parameter(Mandatory)][string]$Name, [Parameter(Mandatory)][string]$BuildDir,
      [Parameter(Mandatory)][ValidateSet('bench','server')][string]$Mode, [string]$Extra = '', [switch]$Rewrite, [switch]$RewriteControl,
      [string]$Req = (Join-Path $PSScriptRoot 'prompts\req_l8.json'), [string]$OutDir = (Join-Path $PSScriptRoot 'results'))
$ErrorActionPreference = 'Stop'
if ($Rewrite -and $RewriteControl) { throw 'Choose one rewrite profile' }
if (($Rewrite -or $RewriteControl) -and $Mode -ne 'server') { throw 'Rewrite profiles require server mode' }
if (-not $env:MODELS_DIR) { throw 'Set $env:MODELS_DIR' }
New-Item -ItemType Directory -Force $OutDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path
$M = Join-Path $env:MODELS_DIR 'luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf'
$MMPROJ = Join-Path $env:MODELS_DIR 'qwen4\mmproj-Qwen4-35B-A3B-Q8_0.gguf'
if ($Mode -eq 'server') { $Req = (Resolve-Path $Req).Path }
if (Get-Process llama-server, llama-bench -ErrorAction SilentlyContinue) { throw 'STOP: another llama process is running' }
$log = Join-Path $OutDir "$Name.$Mode.log"
Set-Location $BuildDir
$ver = (cmd /c ".\llama-bench.exe --version 2>&1" | Out-String).Trim()
"$(Get-Date -Format s)`n$ver" | Out-File $log -Encoding utf8

function Get-Mods($proc) {
  try { ($proc.Modules | Where-Object { $_.ModuleName -match 'ggml|llama|amdhip|hipblas|rocblas|vulkan' } |
        ForEach-Object { $_.ModuleName }) -join ' ' } catch { 'modules: n/a' }
}

if ($Mode -eq 'bench') {
  $args_ = @('-m', $M, '-ncmoe', '30', '-fa', '1', '-ctk', 'q8_0', '-ctv', 'q8_0', '-b', '2048', '-ub', '2048',
             '-t', '6', '-lm', 'dio', '-p', '2048', '-n', '128', '-d', '65536', '-r', '2', '-o', 'md', '-v')
  if ($Extra) { $args_ += $Extra.Split(' ') }
  "cmd: llama-bench $($args_ -join ' ')" | Out-File $log -Append -Encoding utf8
  $p = Start-Process .\llama-bench.exe -ArgumentList $args_ -NoNewWindow -PassThru `
        -RedirectStandardOutput "$log.out" -RedirectStandardError "$log.err"
  Start-Sleep 20; "--- loaded modules ---`n$(Get-Mods $p)" | Out-File $log -Append -Encoding utf8
  $p.WaitForExit(); "exit=$($p.ExitCode) $(Get-Date -Format s)" | Out-File $log -Append -Encoding utf8
  Get-Content "$log.out" | Where-Object { $_ -match '^\|' } | Out-File $log -Append -Encoding utf8
  Get-Content "$log.out" | Where-Object { $_ -match '^\|' }
} else {
  $port = 18095
  $msg = 'Thinking budget used up. Make the next tool call now. Do not re-read files or restate rules.'
  $args_ = @('-m', $M, '--mmproj', $MMPROJ, '-ngl', '99', '-t', '6', '-fa', 'on', '-np', '1', '--jinja',
             '-ncmoe', '30', '-c', '131072', '-ctk', 'q8_0', '-ctv', 'q8_0', '-b', '2048', '-ub', '2048',
             '-lm', 'dio', '-cram', '2048', '-ctxcp', '16', '-cms', '2048', '--reasoning-preserve',
             '--reasoning-budget', '3000', '--reasoning-budget-message', "`"$msg`"",
             '--spec-type', 'draft-mtp,ngram-mod', '--spec-draft-n-max', '2', '-ctkd', 'q8_0', '-ctvd', 'q8_0',
             '--host', '127.0.0.1', '--port', "$port")
  if ($Rewrite -or $RewriteControl) {
    $settings = @{'-ncmoe'='28'; '-cram'='0'; '-ctxcp'='0'; '--spec-type'='ngram-mod'}
    if ($Rewrite) {
      $settings['--spec-type'] = 'ngram-simple,ngram-mod'
      $args_ += @('--spec-ngram-simple-size-n','24','--spec-ngram-simple-size-m','64')
    }
    foreach ($flag in $settings.Keys) {
      $idx = [array]::IndexOf($args_, $flag)
      if ($idx -lt 0) { throw "missing $flag" }
      $args_[$idx+1] = $settings[$flag]
    }
  }
  if ($Extra) { $args_ += $Extra.Split(' ') }
  "cmd: llama-server $($args_ -join ' ')" | Out-File $log -Append -Encoding utf8
  $p = Start-Process .\llama-server.exe -ArgumentList $args_ -NoNewWindow -PassThru `
        -RedirectStandardOutput "$log.out" -RedirectStandardError "$log.err"
  try {
    $ok = $false
    for ($i = 0; $i -lt 600; $i++) {
      Start-Sleep 2
      if ($p.HasExited) { throw "server exited early, code $($p.ExitCode)" }
      try { $h = Invoke-RestMethod -TimeoutSec 3 "http://127.0.0.1:$port/health"; if ($h.status -eq 'ok') { $ok = $true; break } } catch {}
    }
    if (-not $ok) { throw 'server not ready in 20 min' }
    "--- loaded modules ---`n$(Get-Mods $p)" | Out-File $log -Append -Encoding utf8
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = & curl.exe -s "http://127.0.0.1:$port/v1/chat/completions" -H 'Content-Type: application/json' -d "@$Req"
    $sw.Stop()
    $r | Out-File (Join-Path $OutDir "$Name.server.json") -Encoding utf8
    $j = $r | ConvertFrom-Json
    $t = $j.timings
    $line = 'prompt_n={0} prompt_tps={1:N1} prompt_s={2:N1} | gen_n={3} gen_tps={4:N1} gen_s={5:N1} | draft {6}/{7} | step_s={8:N1} | finish={9}' -f `
      $t.prompt_n, $t.prompt_per_second, ($t.prompt_ms/1000), $t.predicted_n, $t.predicted_per_second, ($t.predicted_ms/1000),
      $t.draft_n_accepted, $t.draft_n, (($t.prompt_ms + $t.predicted_ms)/1000), $j.choices[0].finish_reason
    $line | Out-File $log -Append -Encoding utf8
    $line
  } finally {
    if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
    Start-Sleep 3
  }
}
