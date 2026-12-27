# Session — the public indexes rebuild on GitHub

## How to get back
- Transcript: [f8d316fd-b18e-478f-853a-c32c4cc0b55b.jsonl](file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/f8d316fd-b18e-478f-853a-c32c4cc0b55b.jsonl)
- Session ID: `f8d316fd-b18e-478f-853a-c32c4cc0b55b`
- Resume: `cd ~/work/apple && claude --resume f8d316fd-b18e-478f-853a-c32c4cc0b55b`
- Fixed: 2026-12-27, request at the prompt "fix the automatic index rebuild. fix the pdfworkshop ocr fault" (card written 2026-12-27T15:08Z)

## What happened
Every GitHub run failed: bin/wiki-index.py had become a pointer to ~/work/convey, a private repo GitHub cannot see. A bundled copy now sits beside it and refreshes itself on this Mac. A second fault was waiting behind the first: the Mac listed untracked tools and links that only resolve here, so the two sides would have kept overwriting each other. Both now list only what git tracks.

## RESULT
- direct-push, no PR. Files: bin/wiki-index.py, bin/_wiki_index_bundled.py, bin/gen-skill-indexes.py, hooks/pre-commit, .github/workflows/auto-regen.yml, tests/test-index-rebuild.sh, this card. Commit: `git log -- bin/_wiki_index_bundled.py`
