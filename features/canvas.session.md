# canvas: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/3aefc6f8-f87b-4035-9c8b-1dcef35cf795.jsonl
- Session ID: `3aefc6f8-f87b-4035-9c8b-1dcef35cf795`
- Resume: `claude --resume 3aefc6f8-f87b-4035-9c8b-1dcef35cf795`
- 2027-01-01, same session as [shelf](shelf.session.md).
- Card: [canvas.feature](canvas.feature)
- Do not publish the transcript: it lists private file names.

## What was asked
Esa: "i'd like to get macOS to show me an empty canvas, where no windows are open, and then i could show up a new
terminal, or dismiss a window. so like 'one window at a time'." And: "query what's on the window (like i already kinda
do with findterm), but do the same thing across safari tabs too ... so like a spotlight for windows."

Then: "i still need a way of alleviating my nervous memory pressure ... if i just had this specific terminal window
viewable to me, that'd be splendid." And, on a first version started with `canvas here`: "no.. that's not how we think
about this, please. the command can't be something i run on the terminal." So it became the way the screen behaves.

## RESULT
- Files: canvas/Canvas.swift, canvas/build.sh, bin/canvas, bin/test-canvas, bin/findterm (quiet jump, faster
  transcripts), commands/canvas.md, wiki/concepts/canvas.md, skill.md, wiki/log.md, .gitignore.
- direct-push, no PR. Commits: `git log -- features/canvas.feature`.
