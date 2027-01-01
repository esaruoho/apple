# Session: session cards no longer slow down commits

Esa, 2027-01-01: "can't github yaml action actually take care of apple session cards for a git commit itself?"

GitHub cannot see the Claude transcripts the list is made from, and the repo is public, so they should not
be sent there. The cost was rereading 1.1 GB on every commit that touched a card. The generator now
remembers its place in each transcript.

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-merlib-dump/52cb40d9-ef7b-4b4b-9901-7c7488c94ace.jsonl
- Resume: `claude --resume 52cb40d9-ef7b-4b4b-9901-7c7488c94ace`
- Written: 2027-01-01 18:29 (Finnish time)

## RESULT
- Direct push, no PR. Files: features/gen-sessions.py, features/test_gen_sessions.py, this card.
