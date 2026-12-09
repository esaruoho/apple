# Session — ccfm rename (2026-12-09)

How to get back:
- Transcript: `/Users/esaruoho/.claude/projects/-Users-esaruoho-work-convey/d8e31281-59e3-4a1a-b075-c981895afeb7.jsonl`
- Session ID: `d8e31281-59e3-4a1a-b075-c981895afeb7`
- Resume: `claude --resume d8e31281-59e3-4a1a-b075-c981895afeb7`

Esa found Apple's new `fm` CLI on the Mini (macOS 27) with system/PCC models, accepted its license (`sudo fm license`),
and proved `fm chat --model pcc` from Terminal. Esa: "rename our fm so we don't run the wrong one … be sure the stuff
that uses our fm actually works". A helper agent did `git mv bin/fm bin/ccfm` and updated every executing caller;
verified on the Mini (`which -a fm` -> /usr/bin/fm only; `ccfm` answers).

## RESULT
Delivery: direct-push, no PR. apple 8de61842 (rename + callers + docs); convey e06bff598 (RI-001 inventory label).
