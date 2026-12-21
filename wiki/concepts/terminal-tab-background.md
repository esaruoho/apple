---
description: Per-tab background tinting for Terminal.app and iTerm2 (`bin/background`) while keeping TUI skins (`agy`, Claude Code) and shared profiles (`Clear Dark`) intact — plus two Terminal.app AppleScript traps.
---

# Per-tab terminal background tinting (`bin/background`)

When several `agy` or Claude Code sessions are open at once in `Terminal.app` or `iTerm2`,
[`bin/background`](../../bin/background) (`!background pink` inside `agy`, `/background pink` via
[`commands/background.md`](../../commands/background.md), or bound to a Loupedeck button) tints
**only that tab's canvas** while keeping the TUI's foreground/accent skin and the shared Terminal
Profile untouched.

```bash
background pink                  # dark berry-pink (tuned for dark TUI skins)
background pink "ppt slides"     # tint + set custom tab title
background blue                  # ocean blue
background gold                  # warm amber/gold
background #2a1025               # custom 6-digit hex
background --light pink          # pastel tint for light TUI skins
background reset                 # restore profile colour + translucency (e.g. Clear Dark)
background reset --all           # restore every open tab
background                       # show current tab TTY, profile, colour, and presets
```

## Why it works cleanly under `agy`

`agy` themes leave `paintScreen` off by default (and `Terminal.app` ignores `OSC 11` background
escapes anyway), so the TUI draws text/accents over the terminal's native canvas background.
Changing `background color of tab` in `Terminal.app` (or `background color of session` in `iTerm2`)
repaints live underneath a running alt-screen TUI with zero restart.

## Two traps learned building it (2026-12-21)

1. **`Terminal.app` mutates `current settings of tab` in place when you set `background color`:**
   Reading `background color of current settings of tab` after tinting returns the **tinted**
   colour, not the profile's original colour — and copying an RGB tuple back also flattens
   `Clear Dark`'s blur/translucency to opaque. Always reset by re-attaching the master profile by
   name:
   ```applescript
   set pName to name of current settings of t
   set current settings of t to settings set pName
   ```
2. **`!cmd` inside `agy` runs on a transient child PTY:**
   `os.getpid()` inside an `agy` `!` command or tool call sees a child PTY (e.g. `/dev/ttys005`)
   that is *not* in `Terminal.app`'s tab list, while its parent `agy` holds the real tab PTY
   (`/dev/ttys003`). Walk the **entire** `ps` parent chain up to PID 1, collect every `/dev/tty*`
   seen, and intersect with open Terminal/iTerm2 tab TTYs; fall back to `selected tab of front
   window` only when launched with no terminal ancestor (Loupedeck / Shortcuts).

Related: [tui-rulebook](tui-rulebook.md), [findterm-terminal-tab-search](findterm-terminal-tab-search.md).
