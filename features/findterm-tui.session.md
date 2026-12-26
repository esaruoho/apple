# Session — findterm-tui

Report card: `findterm-tui.feature`. Code: `bin/findterm-tui`.

## How to get back (Ctrl-C fix)

- Transcript: [c8d1eca7….jsonl](file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/c8d1eca7-de68-4d95-9391-9504ce0f560d.jsonl)
- Session ID: `c8d1eca7-de68-4d95-9391-9504ce0f560d`
- Resume: `claude --resume c8d1eca7-de68-4d95-9391-9504ce0f560d`
- Date: 2026-12-26 17:26 EET

## The request

> "i am pressing findterm korn, and when it shows, i realize, i wanna search finterm kron,
> but ctrl-c doesn't let me exit out."

## What was found and changed

- Raw mode turns Ctrl-C into an ordinary byte, and the tab read (about 8.5 s, 38 tabs) blocked
  the loop that reads it. The read now runs in a background thread.
- Extended key encodings of Ctrl-C were ignored entirely. They are now decoded.
- Pressing down with no matches set the cursor to -1 and crashed. It is now clamped.

## What was verified

Pseudo-terminal runs of the real program: Ctrl-C mid-read (plain, kitty, xterm) and
korn → kron retyped mid-read. Not checked by hand in a Terminal.app or iTerm2 window.

## RESULT

Direct push to main, no PR: `git log -- bin/findterm-tui features/findterm-tui.feature`
