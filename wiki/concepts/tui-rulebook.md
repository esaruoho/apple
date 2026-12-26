---
description: The TUI rulebook — the rules every full-screen terminal program (TUI) in this repo must follow: colour depth per terminal (shared bin/_tui2026.py), Terminal.app vs iTerm2, mouse, width, alt-screen cleanup, speed, gentle cues, and how to verify. Each rule was learned from a real failure.
---

# TUI rulebook

Read this **before building or changing any TUI** (full-screen terminal program) in this repo.
Every rule below came from something that broke. Reference implementation:
[`bin/findterm-tui`](../../bin/findterm-tui) ([findterm page](findterm-terminal-tab-search.md)).

## 1. Colour: detect the terminal, never assume 24-bit

- Build **every** TUI on the shared look [`bin/_tui2026.py`](../../bin/_tui2026.py): colours via
  `T.fg()/T.bg()/T.C[...]` (ANSI tools) or `T.curses_theme()` (curses pickers). Never hand-write
  `ESC[38;2;R;G;Bm`, never start a second colour helper (one was re-rolled and removed 2026-12-11).
- iTerm2 (`TERM_PROGRAM=iTerm.app`) → 24-bit. **Terminal.app (`Apple_Terminal`) → 256-colour,
  even if `COLORTERM=truecolor`**: that variable is often inherited from an iTerm parent shell
  and lies. Terminal.app fed 24-bit colour paints garbage blocks and garbles typing
  (the stuck-menu restore, 2026-12-10). Override: `TUI_COLOR=truecolor|256`.
- Sessions you *launch* into Terminal.app: `TERM=xterm-256color`, `COLORTERM` unset.

## 2. Support both Terminal.app and iTerm2

They are scripted completely differently. Terminal.app: windows → tabs, with `history`,
`processes`, `busy`. iTerm2: windows → tabs → **sessions** (split panes), with `contents`,
`is processing`, and no process list (use `ps -t <tty>`). A Terminal-only tool silently finds
**nothing** in iTerm2. Query an app only `if application "X" is running` — never launch it.

## 3. Mouse

SGR reporting: enable `ESC[?1000h` + `ESC[?1006h`, parse `ESC[<b;x;yM`. Clicking any line of an
item acts on it; the wheel scrolls.

## 4. Width

Read `stty size </dev/tty`, not `tput cols` inside `$(...)` (returns 80) —
[terminal-width-detection](terminal-width-detection.md). Re-read it on every redraw so resizes reflow.

## 5. Always leave the terminal as you found it

Enter with alt-screen + hidden cursor (`?1049h ?25l`) and mouse on; in a `finally`, turn mouse
off, show the cursor, leave the alt-screen (`?1006l ?1000l ?25h ?1049l`) and restore `termios`.
A crash that skips this leaves the user's tab unusable.

## 6. Speed: slow read once, filter in memory

Do the expensive part (osascript dumps, transcript reads) **once** at start; every keystroke
then filters in memory. Offer a key (^R) to re-read. A TUI that re-runs osascript per keystroke
is unusable.

**Never block the key loop.** In raw mode Ctrl-C is just a byte you must read, so a slow read on
the main thread makes the TUI impossible to quit (findterm, 2026-12-26). Run it in a background
thread. Also accept the extended encodings of Ctrl-C (`ESC[99;5u`, `ESC[27;5;99~`).

## 7. Another TUI's screen is not its history

Claude Code and other TUIs redraw in place, so a tab's scrollback holds almost nothing of them.
Read what they save (Claude: `~/.claude/projects/*/<sessionId>.jsonl`), skipping `isMeta`
records and `<system-reminder>` text.

## 8. Gentle attention cues

One blink, dim (`{14000,3000,3000}` for 0.3 s), then restore the saved colour. Never repeated
full-bright flashes (Esa, 2026-12-10).

## 9. Verify before claiming it works

- Pure logic (matching, colour mapping) gets a headless test run first.
- Then **look**: screenshot the TUI in **both** Terminal.app and iTerm2 and Read the screenshot.
  An env-var test proves the codes, not that it looks right.
- When restoring or launching many sessions: do **one**, screenshot, then the rest.

## 10. When it "hangs", check the machine first

If the TUI freezes and even plain `ps` hangs, the Mac is stalling
([windowserver-watchdog-logout](windowserver-watchdog-logout.md)), not your code. Run the
plain-list mode (`findterm -l word`): if it hangs too, it's the machine. Snapshot with
`bin/session-checkpoint stalled`. When something breaks right after *your* change, suspect your
change first — but prove it.

## Audit

Which tools conform: [tui-rulebook-audit-2026-12-11](../../analysis/tui-rulebook-audit-2026-12-11.md).
