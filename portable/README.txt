AMD G.O.A.T v0.2.0 | File rewrite | Windows x64 | Radeon gfx1030

Tested on RX 6800 XT 16 GB, Ryzen 5 5600, 32 GB RAM, Windows 11.
Native Zen 3 build. Other CPU instruction sets and GPUs are untested.

1. Extract the entire ZIP to a writable folder.
2. Put these files beside Start-Rewrite.cmd in the folders shown below.
   Alternatively set MODELS_DIR to an existing models folder with this layout.

   models\luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00001-of-00002.gguf
   models\luce\LuceQwen4-35B-Fast-UD-Q4_K_XL-00002-of-00002.gguf
   models\qwen4\mmproj-Qwen4-35B-A3B-Q8_0.gguf

   Model source https://huggingface.co/Lucebox/LuceQwen4-35B-Fast-GGUF
   Weights and projector are separate downloads.

3. Double-click Start-Rewrite.cmd. Wait for the model to load.
   Connect your local client to http://127.0.0.1:8080/v1
   Press Ctrl+C in the server window to stop.

This preset targets editing existing files. For new code, keep your MTP profile.
The server listens on loopback only. Do not expose it to the network.
Monitor GPU temperature and memory when running long prompts.

llama.cpp b13580 + AMD G.O.A.T patch, ROCm 10.4.0a20261212 nightly.
https://github.com/CpeculantIC11/AMD-G.O.A.T/releases/tag/v0.2.0
