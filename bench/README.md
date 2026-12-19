# Measuring

| file | what it does |
|---|---|
| `make_prompts.py` | rebuilds `req_l8.json` (server test) and `ppl_text.txt` (perplexity) from llama.cpp `e3473aa5c` and checks sha256 |
| `native_cmp.ps1` | Windows: `-Mode bench` runs llama-bench at 64k; `-Mode server` runs preset L8 and sends `req_l8.json` |
| `run_bench.sh` | Linux: llama-bench with a per-second log of GPU power, temperatures, clock, VRAM and free RAM |
| `rover_log_stats.py` | sums a whole agent session from a llama-server log: tokens, average speeds, accepted drafts, requests, errors |
| `prompts/quality_prompt.txt`, `prompts/req_quality.json` | short deterministic quality check (temperature 0, seed 42): find the bugs in 3 small functions |

The test prompts contain only public llama.cpp text and code written for this test.

## Measure your card

1. **Generate the prompts.**
   ```bash
   git clone https://github.com/ggml-org/llama.cpp llama.cpp-e3473aa && git -C llama.cpp-e3473aa checkout e3473aa5c
   python bench/make_prompts.py llama.cpp-e3473aa bench/prompts
   ```
   Both files must print "matches the published runs".
2. **Close everything that uses the GPU.** The scripts stop if another llama process is running.
3. **Run the bench, then the server test,** for each build you want to compare:
   ```powershell
   $env:MODELS_DIR = 'C:\models'
   bench\native_cmp.ps1 -Name mycard_native -BuildDir <build> -Mode bench
   bench\native_cmp.ps1 -Name mycard_native -BuildDir <build> -Mode server
   ```
   On Linux, use `run_bench.sh` with the same llama-bench flags, and `configs/run_server_l8.sh` with
   `curl -s http://127.0.0.1:8080/v1/chat/completions -H "Content-Type: application/json" -d @bench/prompts/req_l8.json`.
4. **Adjust for a different card.**
   - With less VRAM, raise `-ncmoe` until it loads.
   - With more VRAM, lower it.

   Write down the value you used.
5. **Compare builds fairly.** Use the A-B-A order: old build, new build, old build again. The first run after a boot is slower.

## What to send

Open an issue titled `Results: <GPU>` with this:

```
GPU / VRAM:            e.g. RX 7800 XT 16 GB
CPU / RAM:             e.g. Ryzen 7 5700X, 32 GB DDR4-3200
OS + GPU driver:       e.g. Windows 11, Adrenalin 25.x / Ubuntu 24.04, ROCm ...
GPU limits:            stock, or clock/voltage/power changes
llama.cpp build:       output of llama-bench --version, and how it was built (native / prebuilt / Vulkan)
CPU features line:     the "CPU :" part of system_info (llama-bench -v)
ncmoe:                 30, or what you used
bench @64k:            pp ... t/s, tg ... t/s   (the "| ... |" lines from the log)
server L8:             the prompt_n=... line printed by native_cmp.ps1
```

Leave out logs with paths or user names. The two summary lines are enough.
