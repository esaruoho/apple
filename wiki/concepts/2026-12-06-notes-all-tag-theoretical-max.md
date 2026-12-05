# #all — theoretical maximum of the Notes hashtag brains (2026-12-06)

Measured on the Mini 2026-12-06 00:2x.

## Distinct brains reachable today
Local / own hardware: Flubuild Qwen (Bluefield), MLX Qwen3-4B (Mini :8080), Apple FM (Mini), ZBook qwen3:8b (Ollama, Tailscale; qwen3:4b also there).
Cloud: Puter (Qwen 3.8 Max, DeepSeek V4 Pro, GPT-OSS 120B), FreeLLMAPI gateway :3001.

FreeLLMAPI: 402 models listed, 66 chat-capable+available (Gemini 2.5–4.x family, Gemma 4, Claude 4.5 trio, gpt-oss-120b/20b,
qwen3.8-27b, GLM-5.3-flash, MiniMax M3.1, Mistral Large 4, Nemotron 3/3.5, Step-5, …). Many are near-duplicates (Gemini aliases).

Theoretical max: ~4 local + 3 Puter + 66 gateway ≈ 73 answers per question.

## Recommended shape
- `#all` = one answer per distinct family (~12–15): Flubuild, MLX, ZBook, Apple FM, Puter Qwen 3.8 Max, DeepSeek V4 Pro,
  GPT-OSS 120B (Groq), qwen3.8-27b, a Gemini Pro, Claude, GLM, Mistral Large, Nemotron Ultra, MiniMax.
- `#everything` (opt-in) = all 66 gateway models too; huge note, rate limits → many "no answer" lines.
- Each section carries its own time ("55 s", "4 min 10 s"), measured per brain in multi-brain; single-tag replies get the
  total time in the footer from notes-process.

## ZBook vs Flubuild (measured 2026-12-06 00:1x via Ollama /api/ps)
- ZBook: qwen3:8b, 8.2B params, Q4_K_M, 6.2 GB loaded, only 2.37 GB on the GPU (rest on CPU) → ~4.4 tok/s, context 4096.
  Likely a ~4 GB GPU. Total RAM unknown (Ollama doesn't report it; needs nvidia-smi + free on the ZBook).
- Flubuild: Qwen2.5-7B-Instruct-AWQ (vLLM on Bluefield/bg-archivist).
- Quality: Qwen3-8B is a generation newer than Qwen2.5-7B and generally stronger at reasoning; Flubuild is much faster.
- Bigger on ZBook: anything past ~8B spills more to CPU and gets slower. A 14B Q4 (~9 GB) would run at maybe 1–2 tok/s if RAM allows.
  A small MoE like Qwen3-30B-A3B (~18 GB Q4, only 3B active) could be fast-ish on CPU IF the ZBook has ≥32 GB RAM.
  No "Qwen4" has been released to my knowledge; the newest Qwen in this fleet is qwen3.8-27b on the gateway and Qwen 3.8 Max on Puter.

## Verified live models (2026-12-06)
- MLX (Mini :8080 /v1/models): mlx-community/Qwen3-4B-Instruct-2507-8bit → Qwen3, 4B.
- Flubuild (bg-archivist vLLM :8000 /v1/models): Qwen/Qwen2.5-7B-Instruct-AWQ → Qwen2.5, 7B, 16k context.
- ZBook (Ollama): qwen3:8b.
- #puter today = ONE random pick of the three per question; Esa wants all three (Qwen 3.8 Max, DeepSeek V4 Pro, GPT-OSS 120B) as separate sections.
- #groq (gpt-oss-120b via FreeLLMAPI → Groq) exists and goes into #all as its own section.

## ZBook probed live (2026-12-06, ssh esa@100.74.150.109, Tailscale "zbook", Windows)
- HP ZBook 15 G4 (2017), Windows 10 Enterprise 19045
- CPU i7-7820HQ, 4 cores / 8 threads (Kaby Lake)
- RAM 15.4 GB total, 7.9 GB free (idle, model unloaded)
- GPU NVIDIA Quadro M2200, 4 GB VRAM (Maxwell, 2015) + Intel HD 630; driver 582.99
- Disk C: 288 GB free
- Ollama: qwen3:4b (2.5 GB), qwen3:8b (5.2 GB). 8b loaded = 2.37 GB on GPU, rest on CPU → ~4.4 tok/s.
Verdict: 16 GB RAM rules out Qwen3-30B-A3B (~18 GB) and makes 14B (~9 GB) a slow squeeze. qwen3:4b fits fully in the 4 GB GPU
(likely 2-3x faster than 8b). Best ZBook model = qwen3:8b for quality, qwen3:4b for speed. Not a machine to grow models on.
