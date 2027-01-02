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

## 2027-01-02: one curtain per display
- Session `741af948-6900-4eaa-836a-a56b45227110` (`claude --resume 741af948-6900-4eaa-836a-a56b45227110`).
- Esa: "the minute i tried to get back to saytv, and selected saytv on the appletv beamed screen, i got a blank page ...
  two screens means two things can be displaying at the same time, especially during screen mirroring."
- Found: one shown window for the whole Mac, while the curtain covered every display.
- Built: plan() per display; no curtain on a full-screen display; a search empties only the display you are on.
- Not tried on the Apple TV: Esa asked not to run `saytv go` again. Checked on the laptop's own display.
- Files: canvas/Canvas.swift, wiki/concepts/canvas.md, features/canvas.feature. Direct push, no PR.
