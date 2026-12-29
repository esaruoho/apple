# Session: OCR filing without data loss

## How to get back
- Transcript: `~/.claude/projects/-Users-esaruoho-work-apple/f8d316fd-b18e-478f-853a-c32c4cc0b55b.jsonl`
- Resume: `claude --resume f8d316fd-b18e-478f-853a-c32c4cc0b55b`
- Date: 2026-12-29

## The request
"Fix convey filing step so no data loss."

## What was found
- A 1965 paper came back from OCR and the original PDF had been replaced (655,037 bytes became 446,984).
- Convey's own filing step writes `X_ocr.pdf`. The replacing was done by `bin/tag-result-handler`.
- A guard added in November told it to leave convey's jobs alone, but it read only the combined
  ledger. Convey had since moved to one ledger per computer, so the guard stopped matching.
- For jobs that were not convey's, replacing the original was the written design.

## What was changed
- The guard reads every ledger file.
- The searchable copy is always `X_ocr.pdf`; the original is never written to.
- An older, different `.txt` or `_ocr.pdf` is kept as `.superseded-<time>`, here and in convey.
- Convey puts the submitted copy back if the original is missing when the result returns.

## Checked
- `bin/test-tag-result-handler`, and convey's round-trip, ledger-shard and mail-handoff tests: all pass.
- The submitted originals survive on the Mini in `ocr-spine-backup/worker-status/uploads`.
