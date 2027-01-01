# shelf: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/3aefc6f8-f87b-4035-9c8b-1dcef35cf795.jsonl
- Session ID: `3aefc6f8-f87b-4035-9c8b-1dcef35cf795`
- Resume: `claude --resume 3aefc6f8-f87b-4035-9c8b-1dcef35cf795`
- 2027-01-01, from 18:05 EET.
- Card: [shelf.feature](shelf.feature)
- Do not publish the transcript: it lists private file names.

## What was asked
Esa: "everytime sublime text opens, it opens up about 340 or 370 markdowns. this causes gigantic memory pressure for
this mac." And: "the current list should be maintained somewhere ... these are the newest tasks, and i'd like to be
able to see these and read these at will, but without it causing a lot of pressure to this laptop's memory."

## What was found
- The load came from 302 windows, not from the files (10 MB).
- 45 tabs held unsaved text. They stayed open in Sublime and were also copied to the shelf.
- The first screenshot showed a bullet repeated on wrapped lines. Fixed in `bin/fm_render.py` `wrap_markdown()`.

## RESULT
- Files: bin/shelf, bin/test-shelf, sublime/shelf_plugin.py, bin/_tui2026.py (`capture`), bin/fm_render.py,
  commands/shelf.md, wiki/concepts/sublime-shelf.md, skill.md, wiki/log.md.
- direct-push, no PR. Commits: `git log -- features/shelf.feature`.
