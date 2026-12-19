# Benchmarks

All numbers are measured, from runs on 18 and 19 December 2026. Each configuration ran once
(`llama-bench` with `-r 2`), with only one llama.cpp process on the machine.
Raw logs are not published. The commands below reproduce the runs.

## Machine

| | |
|---|---|
| GPU | AMD Radeon RX 6800 XT, 16 GB (gfx1030) |
| CPU | AMD Ryzen 5 5600, 6 cores / 12 threads |
| RAM | 32 GB DDR4-3600 |
| OS | Windows 11 Pro (main numbers); Ubuntu 24.04 for the OS comparison |
| GPU driver (Windows) | AMD Adrenalin, driver 32.0.21045.35002 |
| Adrenalin tuning | max frequency 85%, voltage 95%, power limit −6% (card limited because of a 650 W PSU; an unlimited card may be faster) |
| Resizable BAR | off |
| Linux limits | 2026 MHz max clock (85% of 2384), −55 mV, 255 W, governor `performance` |

## Model and settings

- **Model.** LuceQwen4-35B-Fast, `UD-Q4_K_XL`, 2 GGUF shards. It is a Qwen4-35B-A3B MoE ([model page](https://huggingface.co/Lucebox/LuceQwen4-35B-Fast-GGUF), Apache 2.0).
- **Vision projector.** `mmproj-Qwen4-35B-A3B-Q8_0.gguf`, loaded in the server runs.
- **Bench settings.** `llama-bench -ncmoe 30 -fa 1 -ctk q8_0 -ctv q8_0 -b 2048 -ub 2048 -t 6 -lm dio -p 2048 -n 128 -d 65536 -r 2`
  - pp is prompt reading speed and tg is generation speed, both measured at a depth of 64k tokens.
  - **Round** = 2000/pp + 500/tg. It is the time of a typical agent step: read 2k new tokens and write 500.
- **Server "L8".** The preset in [configs/luce_l8.ini](../configs/luce_l8.ini): 128k context, KV cache q8_0,
  experts of 30 layers on the CPU, MTP and n-gram drafts. One request:
  [`req_l8.json`](../bench/make_prompts.py), with 77,967 prompt tokens and about 2,500 generated tokens.
  - The request is llama.cpp docs as background plus a code-editing task, with thinking off.
  - **Step** = prompt time + generation time, from a cold cache.

## 1. Stock vs this setup (server, req_l8.json)

| | build | flags | read t/s | gen t/s | step |
|---|---|---|---:|---:|---:|
| **Stock** | official b13502 `win-vulkan-x64` release | `-m <model> -c 131072`, all else default | 209 | 25.0 | 473.3 s |
| **This repo** | native ROCm b13502 | preset L8 | **861** | **66.3** | **128.6 s** |

This setup is 3.7× faster on the same request.

- **Stock with `-c 65536`.** The request does not fit: the server answers 400 "exceeds the available context size".
  This is a context limit, not a memory limit. `-c 131072` is the only flag added to the stock run, so it has the same context as L8.
- **Stock memory placement.** With all defaults, the stock server fitted the model by itself: some tensors on the CPU,
  4 slots, mmap. It did not run out of memory.
- **Stock drafts.** It used no MTP or n-gram drafts.

## 2. Builds side by side, bench at 64k (Windows)

Runs went in the order A1, B, A2, C. A1 and A2 are the same build, run before and after B to catch drift.

| run | build | pp t/s | tg t/s | round |
|---|---|---:|---:|---:|
| A1 | lemonade b13219, first run after boot | 565.21 ± 11.51 | 15.09 ± 0.14 | 36.7 s |
| B | **native** b13219 (`e3473aa5c`) | 609.96 ± 0.59 | **21.42** ± 0.08 | **26.6 s** |
| A2 | lemonade b13219 | 610.40 ± 0.79 | 15.38 ± 0.15 | 35.8 s |
| C | **native b13502** (`fc811bad2`) | **976.43** ± 0.30 | 21.33 ± 0.07 | **25.5 s** |

- **Native vs lemonade, same commit.** Generation is +40% in `llama-bench` at 64k depth (15.38 → 21.42 t/s, runs A2 and B). On the real L8 server request the gain is smaller (section 3: 175.0 → 166.1 s, −5%). The lemonade `ggml-cpu.dll` reports all CPU features
  as 0, while the native one has SSE3/SSSE3/AVX/AVX2/F16C/FMA/BMI2 = 1. The experts of 30 layers run on that CPU code.
- **b13502 vs b13219.** Prompt reading is +60% and generation is the same.

## 3. Server, preset L8 (Windows)

| build | read t/s | gen t/s | drafts accepted | step |
|---|---:|---:|---:|---:|
| lemonade b13219 | 612.4 | 52.7 | 2391 / 2878 | 175.0 s |
| native b13219 | 631.6 | 58.9 | 2390 / 2880 | 166.1 s |
| **native b13502** | **861.1** | **66.3** | 2396 / 2894 | **128.6 s** |
| native b13502 + `--moe-cache-fit` | 618.6 | 56.0 | 2390 / 2880 | 171.6 s |

- **Same answer from b13219 builds.** Lemonade and native b13219 gave the same answer character for character.
- **b13502 answer.** b13502 answered differently (2521 tokens). It also added the 4 requested `log.debug` calls, and the code compiles.

## 4. Windows vs Linux (same commit, same request)

| build | Windows step | Linux step |
|---|---:|---:|
| lemonade b13219 | 175.0 s | 175.7 s |
| native b13219 | 166.1 s | 167.2 s |

The difference is under 1%, and the answers are the same. The operating system does not matter here; the build does.

Linux bench for reference (ncmoe 29, Linux limits above):

| | tg @64k | round @64k |
|---|---:|---:|
| lemonade | 14.95 | 37.1 s |
| native | 25.81 | 23.0 s |

These Linux numbers are not directly comparable with section 2, because ncmoe and the clock limits differ.

## 5. Quality: perplexity

`llama-perplexity -c 512 --chunks 20` on `ppl_text.txt` (from [bench/make_prompts.py](../bench/make_prompts.py)), with L8 flags.

| build | PPL |
|---|---:|
| Linux b13219 (lemonade and native) | 3.7230 ± 0.1310 |
| Windows lemonade b13219 | 3.7299 ± 0.1299 |
| Windows native b13219 | 3.7299 ± 0.1299 (all 20 chunks equal to lemonade) |
| Windows native b13502 | 3.7116 ± 0.1292 |

- **Native vs lemonade.** The native build does not change the numbers: same PPL and same answers.
- **Windows vs Linux.** The same build gives slightly different PPL on Windows and Linux (3.7299 vs 3.7230).
  Compare each OS with itself.

## 6. A real agent session ("rover" task)

Here a coding agent builds a brick model of a rover in Python, step by step, through an OpenAI-compatible
client. The task, prompt and preset were the same in both sessions; only the build differed.
Numbers come from the server log: [bench/rover_log_stats.py](../bench/rover_log_stats.py).

| | lemonade b13219 | native b13502 |
|---|---:|---:|
| time, first request to last answer | 24.1 min | **7.7 min** |
| model busy | 19.8 min | 6.7 min |
| prompt tokens read (not from cache) | 104,468 | 74,281 |
| tokens generated | 12,914 | 8,759 |
| **read speed** | 297 t/s | **655 t/s** |
| **generation speed** | 15.4 t/s | **30.6 t/s** |
| drafts accepted (MTP + n-gram) | 65% | 53% |
| requests | 30 | 24 |
| server errors | 1 (client dropped the connection) | 0 |
| build script runs (with an error) | 8 (2) | 6 (1) |
| parts in the final model | 50 | 37 |

- **Both sessions finished** with a rendered video.
- **What is comparable.** An agent takes a different path each time, so only the speeds compare directly.
  The totals depend on what the model chose to build: the native session built a smaller model.
- **Why speeds are lower than in section 3.** Average generation is lower here than in the single-request
  test because an agent mostly writes new code, where n-gram drafts help little.

## What hurts

- **`--moe-cache-fit` (b13502, llama-server only).** On this card with the L8 preset it chose `--moe-cache-mib 889`
  and made the step slower: 128.6 → 171.6 s. Reading fell back to the b13219 level, and the answer became identical to b13219.
  Do not use it on a 16 GB RDNA2 card without measuring it first. `scripts/moe-cache-tune.py` was not tested.
- **`CMAKE_CROSSCOMPILING` in the build.** The lemonade workflow sets it, and in cross mode ggml silently turns `GGML_NATIVE` off.
- **mlock with this model** fails (VRAM out of memory on the MTP compute buffer), so the preset loads with `dio`.
- **MSVC from VS 2026** does not compile HIP (llama.cpp issue #22570). Use VS 2022 Build Tools.

## Notes and open questions

- **Older baseline does not reproduce.** Earlier notes had a 32.6 s round for lemonade on Windows (tg 17.01).
  On 19 December the same flags gave 35.8–36.7 s. The cause is unknown (driver, Adrenalin limits or warm-up).
- **First bench after boot.** The first run after a boot reads 7% slower (565 vs 610 t/s). Run the A-B-A order, or throw away the first run.
- **Why b13502 server generation is faster.** In the server, b13502 generates 13% faster than b13219, while bench tg
  is the same. This may come from speculative decoding, but it was not checked.
- **Budget message text.** The reasoning-budget message in the published preset is shorter than in the measured runs
  (a task-specific sentence was removed). It does not affect these numbers: thinking is off in `req_l8.json`.
