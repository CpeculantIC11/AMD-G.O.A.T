# AMD G.O.A.T v0.4.0: starts llama-server in the fast mode of the card.
# If it stops while loading, the card is reset by one load in the ordinary mode and the fast mode is tried again.
# Only when the fast mode fails twice does the server stay in the ordinary mode, which is slower.
param([Parameter(Mandatory=$true)][ValidateSet('Chat','Rewrite')][string]$Mode,[Parameter(Mandatory=$true)][string]$Model,[Parameter(Mandatory=$true)][string]$Projector,[int]$Port=8080,[switch]$Ordinary)
$ErrorActionPreference='Stop'
$bin=Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'bin'
$list=@('--host','127.0.0.1','--port',"$Port",'--n-gpu-layers','99','--threads','6','--flash-attn','on','--parallel','1','--jinja',
 '--model',$Model,'--mmproj',$Projector,'--n-cpu-moe','40','--override-tensor','ffn_hot_map=CPU','--ctx-size','131072','--cache-type-k','q8_0','--cache-type-v','q8_0',
 '--batch-size','2048','--ubatch-size','2048','--load-mode','dio','--checkpoint-min-step','2048','--reasoning-preserve','--reasoning-budget','3000',
 '--reasoning-budget-message','Thinking budget used up. Give the final answer or make the next tool call now. Do not re-read files.','--cache-type-k-draft','q8_0','--cache-type-v-draft','q8_0')
if($Mode -eq 'Chat'){ $list+=@('--cache-ram','2048','--ctx-checkpoints','16','--spec-type','draft-mtp','--spec-draft-n-max','6','--spec-draft-sampling','probabilistic') }
else { $list+=@('--cache-ram','0','--ctx-checkpoints','0','--spec-type','ngram-simple,ngram-mod','--spec-draft-n-max','2','--spec-ngram-simple-size-n','24','--spec-ngram-simple-size-m','64') }

function Test-Ready {
 try {
  $q=[Net.WebRequest]::Create("http://127.0.0.1:$Port/health"); $q.Proxy=$null; $q.Timeout=1000; $a=$q.GetResponse(); $ok=[int]$a.StatusCode -eq 200; $a.Close(); $ok
 } catch { $false }
}
function Test-PortBusy {
 $c=New-Object Net.Sockets.TcpClient
 try { $c.Connect('127.0.0.1',$Port); $true } catch { $false } finally { $c.Close() }
}
# Returns the exit code and whether the server ever answered. With -Once it is closed as soon as it answers.
function Invoke-Server([bool]$Fast,[switch]$Once) {
 $i=New-Object Diagnostics.ProcessStartInfo; $i.FileName=Join-Path $bin 'llama-server.exe'; $i.WorkingDirectory=$bin; $i.UseShellExecute=$false
 $i.Arguments=($list | ForEach-Object { '"'+$_+'"' }) -join ' '
 $e=$i.EnvironmentVariables
 $e['ROCBLAS_TENSILE_LIBPATH']=Join-Path $bin 'rocblas\library'; $e['GGML_SCHED_WEIGHT_RING']='3'; $e['GGML_OP_OFFLOAD_MIN_BATCH']='128'; $e['LLAMA_HOT_SWAPS']='32'
 # New in v0.4.0, for the chat mode only.
 foreach($k in 'LLAMA_HOT_LEND','LLAMA_HOT_THREAD','GGML_SCHED_STAGE','LLAMA_MTP_HEAD','LLAMA_MTP_ADAPT'){ $e.Remove($k) }
 if($Mode -eq 'Chat'){ $e['LLAMA_HOT_LEND']='3'; $e['LLAMA_HOT_THREAD']='1'; $e['GGML_SCHED_STAGE']='16'; $e['LLAMA_MTP_HEAD']='98304'; $e['LLAMA_MTP_ADAPT']='1' }
 if($Fast){ $e['GPU_ENABLE_PAL']='0'; $e['GPU_FORCE_BLIT_COPY_SIZE']='256' } else { $e.Remove('GPU_ENABLE_PAL'); $e.Remove('GPU_FORCE_BLIT_COPY_SIZE') }
 $p=[Diagnostics.Process]::Start($i); $ready=$false
 try {
  while(-not $p.WaitForExit(500)){
   if(-not $ready -and (Test-Ready)){ $ready=$true; if($Once){ break }; Write-Host "`nREADY: http://127.0.0.1:$Port/v1   Press Ctrl+C to stop.`n" -ForegroundColor Green }
  }
 } finally { if(-not $p.HasExited){ $p.Kill(); [void]$p.WaitForExit(30000) } }
 @{ Code=$p.ExitCode; Ready=$ready }
}

if(Test-PortBusy){ Write-Host "Port $Port is already in use. Close the other server or set PORT to another number."; exit 1 }
$r=Invoke-Server (-not $Ordinary)
if(-not $r.Ready -and $r.Code -ne 0 -and -not $Ordinary){
 Write-Host "`nThe fast mode of the card did not load. Resetting the card, this takes under a minute...`n" -ForegroundColor Yellow
 Start-Sleep 2
 $r=Invoke-Server $false -Once
 if(-not $r.Ready){ Write-Host "`nThe server does not load in the ordinary mode either. See the messages above: free video memory and RAM are the first things to check." -ForegroundColor Red; exit 1 }
 Start-Sleep 2
 Write-Host "`nTrying the fast mode again.`n" -ForegroundColor Yellow
 $r=Invoke-Server $true
 if(-not $r.Ready -and $r.Code -ne 0){
  Start-Sleep 2
  Write-Host "`nThe fast mode failed twice. Starting in the ordinary mode, it is about 20% slower.`n" -ForegroundColor Yellow
  $r=Invoke-Server $false
 }
}
exit $r.Code
