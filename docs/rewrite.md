# v0.2.0 · Rewriting an existing file

Use this optional preset when most of the output can be copied from the input. Keep MTP for writing new code. The rewrite profile uses 28 CPU MoE layers, a 131072-token context, no RAM prompt cache and no context checkpoints. It tries ngram-simple (24/64) and ngram-mod. The control uses only ngram-mod. Both use the same patched b13580 executable and the same weights.

## Cold L8 results on RX 6800 XT

Each step is prompt time plus generation time, excluding model load. Each row starts with a fresh server. A separate exploratory ngram-map-k4v run (110.76 s) fell between the first two rows. Two earlier attempts stopped at the RAM guard before the series. The first control had unusually slow prompt processing.

| Pair | Profile | Prompt tok/s | Output tok/s | Step s |
|---|---|---:|---:|---:|
| 1 | Control | 958.12 | 67.73 | 118.388 |
| 1 | Rewrite | 1017.26 | 74.98 | 110.079 |
| 2 | Rewrite | 1015.34 | 74.65 | 110.374 |
| 2 | Control | 1014.05 | 68.06 | 113.720 |
| 3 | Control | 1017.33 | 68.17 | 113.414 |
| 3 | Rewrite | 1017.18 | 75.04 | 110.061 |
| Mean | Control | 996.50 | 67.99 | 115.174 |
| Mean | Rewrite | 1016.59 | 74.89 | 110.171 |

The rewrite preset saved 4.34% of step time. Generation improved 10.15%. The last two pairs show almost no change in prompt speed. Accepted drafts went from 2269/2752 to 2278/2496. All six runs used 77,967 prompt tokens and generated 2,508 tokens with identical answer bytes (SHA-256 84b0ac6c90bc3c93be4611dc78b2c85430c2bfd4845bbc2fe7664050dc0990b2). Matching text only checks repeatability. The rewrite runs left at least 5.28 GiB system RAM and 1.14 GiB VRAM free with browser and Codex open. Peak hotspot reached 98 °C.

The release index averages percentage changes in prompt and generation rates with equal weights. It gained 6.08% over the paired control and 5.13% over the preceding local build (1016.39 / 67.93). Against v0.1.0 (861 / 66.3, 128.6 s), it gained 15.51% and elapsed step time fell 14.33%. That historical comparison includes the PSU replacement, restored factory GPU settings and changed case ventilation. It cannot isolate software gains.

## Stability

Only 24 of 30 server-reported three-second rewrite intervals reached 50 tok/s. On a separate JavaScript spatial grid task with 65,536 cached tokens and 1,500 generated tokens, the rewrite profile averaged 28.54 tok/s. Adding MTP with draft limit 4 reached 55.18 tok/s on one run but only 2 of 9 complete three-second streaming intervals reached 50. The median was 48.67. A second task using this MTP combination stopped when free VRAM fell to 0.45 GiB, below the 0.5 GiB guard. These samples miss our target of 90% of intervals at 50 or higher. Answers differed on this task. We make no general speed or quality claim.

## Reproduce on Windows

Follow the [toolchain guide](../build/README.md) and the [model layout](../README.md). From the project root with a full llama.cpp clone in llama.cpp and the compiler environment active, run these commands in PowerShell. Keep the prompt checkout separate from the build. Leave GOAT_PLE_LRU, GOAT_WAYS and GOAT_ADAPTIVE_MTP unset.

~~~powershell
git -C llama.cpp worktree add --detach ../goat-src 5e6424ef90123734b8e31f952c86c5ff0b709900
git -C llama.cpp worktree add --detach ../prompt-src e3473aa5c
git -C goat-src apply --check ../build/rdna2/goat-b13580.patch
git -C goat-src apply ../build/rdna2/goat-b13580.patch
.\build\windows\build_native.bat goat-src build-rewrite bin-rewrite
$env:MODELS_DIR = 'C:\models'
python bench/make_prompts.py prompt-src bench/prompts
.\bench\native_cmp.ps1 -Name control1 -BuildDir bin-rewrite -Mode server -RewriteControl
.\bench\native_cmp.ps1 -Name rewrite1 -BuildDir bin-rewrite -Mode server -Rewrite
~~~

Check the L8 request SHA-256 against the generator. Repeat in reverse order, then original order with distinct names. Monitor memory and temperatures separately. We started at GPU edge ≤50 °C with a 300 s wait limit and a hotspot cutoff above 100 °C. The public runner passes the flags directly. For a router preset, render with python configs/render_ini.py configs/luce_rewrite.ini.

The [patch](../build/rdna2/goat-b13580.patch) includes Q5_K/Q6_K tile choices adapted from [draetheus, llama.cpp PR 27558](https://github.com/ggml-org/llama.cpp/pull/27558) at d05dc061bb7316d82b2579151042f5b1aa63f316. See the [upstream license](../build/rdna2/LICENSE-llama.cpp). The separate experimental prefetch filter was inspired by [Strata 0.2.37](https://github.com/Niko1221/Strata/releases/tag/v0.2.37). This filter and adaptive MTP were disabled for the L8 comparison.
