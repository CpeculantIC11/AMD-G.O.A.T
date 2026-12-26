AMD G.O.A.T v0.4.0 | Windows x64 | Radeon gfx1030
Tested on one PC: RX 6800 XT 16 GB, Ryzen 5 5600, 32 GB RAM, Windows 11.
Native Zen 3 build. Other CPUs and GPUs are untested.

SETUP
1. Extract the entire ZIP to a writable folder.
2. Put these files beside Start.cmd in the folders shown below,
   or set MODELS_DIR to an existing models folder with this layout.
   models\luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf
   models\luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00002-of-00002.gguf
   models\qwen4\mmproj-Qwen4-35B-A3B-Q8_0.gguf
   Model source https://huggingface.co/Lucebox/LuceQwen4-35B-Fast-GGUF
   Weights and projector are separate downloads.
3. Double-click Start.cmd for chat, code and agents,
   or Start-Rewrite.cmd for editing large existing files.
   The first start prepares a second model file, about 25 GB, once.
   The weights are copied byte for byte, the original files stay as they are.
4. Connect your local client to http://127.0.0.1:8080/v1
   Press Ctrl+C in the server window to stop.

MEASURED with Start.cmd settings against v0.3.0 on that PC, tokens per second
   Hard questions, steady speed (90% of the time not slower)  53.0 -> 62.4
   Hard questions, average                                    67.6 -> 78.2
   Hard questions, right answers                              25 of 32, both
   After 64k tokens of context, average                       79.4 -> 95.5
   Long story, average                                        48 -> 62
v0.3.1 has the same server files as v0.3.0. Start-Rewrite.cmd keeps its
settings: it is as fast as before. Your numbers will differ.

NEW IN v0.4.0
   Drafts of 2 to 6 tokens, the length follows what the model accepts.
   Drafts are sampled and use a shorter vocabulary, the large model still
   checks every token.
   Free video memory holds more experts while the model writes.
   Experts are counted by the faster kernel for up to 7 tokens at once.

IF THE SERVER STOPS WHILE LOADING
   On our PC the fast mode of the card once failed 11 starts in a row.
   The start file now resets the card and tries again by itself, which
   takes about a minute. If the fast mode fails twice, the server runs in
   the ordinary mode, which is slower.
   To choose the ordinary mode yourself: set GOAT_ORDINARY=1

GOOD TO KNOW
   Uses up to 15.6 GB of video memory. Close games and other GPU programs.
   Free about 20 GB of RAM before the start.
   The first message with a long history still takes time to read.
   The GPU hotspot reached 95 C in our runs. Watch the temperature.
   The server listens on loopback only. Do not expose it to the network.

llama.cpp b13502 with source\goat-b13502.patch, ROCm 10.4.0a20261212 nightly.
Ideas: hot experts in VRAM with live exchange from Strata, loading experts
beside the computation from Avalon (MIT). No code of theirs is included.
The patch includes llama.cpp pull request 35431 (MIT).
https://github.com/CpeculantIC11/AMD-G.O.A.T
