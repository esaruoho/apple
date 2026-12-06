# Mini: which MLX brain fits after freeing :8081 (2026-12-06)

Measured on the Mini 00:5x: 32 GB total, ~22 GB in use (active + wired + compressor), memory_pressure says 68% free.
Running models: MLX Qwen3-4B-8bit on :8080 (4.6 GB), Ollama glm-ocr (4.6 GB, OCR). :8081 GLM-OCR retired (−2.4 GB).
On demand (load, run, unload): mlx_whisper (convey video/whisp transcription, ~1.5–3 GB), Ollama qwen2.5vl:7b
(convey dissect / board detection, ~13 GB — the big one).

On disk: Qwen3-14B-MLX-4bit (7.3 GB, complete). Qwen3.6-27B: only 4.2 GB in cache = incomplete download
(a 27B needs ~15 GB at 4-bit, ~54 GB at bf16) — not runnable as is.

Options, as a REPLACEMENT for the 4B (never beside it — see memory mlx-timeouts-gpu-shared-with-ocr-backlog:
two models in mlx_lm.server = swap death spiral):
- Qwen3-14B-MLX-4bit: ~8.5 GB in memory (+4 GB vs today). Fits; safe as long as qwen2.5vl dissect isn't running at
  the same time as heavy OCR + whisper. Clear quality step up from 4B. Slower (~15–20 tok/s vs ~50).
- Qwen3-30B-A3B 4-bit: ~17 GB, MoE (3B active → fast). Does NOT fit safely beside glm-ocr + qwen2.5vl.
- Qwen3.6-27B 4-bit: ~15 GB. Same: too tight with OCR + dissect.
Recommendation: swap :8080 to Qwen3-14B-MLX-4bit (CONVEY_MLX_MODEL in convey/bin/mlx-server-env.sh + its private
text-only HF cache), watch footprint ~8.5 GB (≥13 GB = a second model got loaded).

The retired MLX OCR server never did whisper. Whisper runs in the convey video / whisp workers via mlx_whisper,
loaded per job. GLM-OCR's use case was only page OCR (PDF page image → text) for the OCR belt.
