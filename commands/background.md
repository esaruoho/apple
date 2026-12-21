---
description: Tint the current Terminal.app or iTerm2 tab background (`pink`, `blue`, `gold`, `green`, `#RRGGBB`, or `reset`) without changing your TUI skin or shared Terminal profile.
allowed-tools: Bash
argument-hint: [<colour|#RRGGBB|reset>] ["<optional tab title>"] [--light] [--all]
---

Run `bin/background` on `$ARGUMENTS`.

Use Bash to execute (one call, then stop):

```
"$HOME/work/apple/bin/background" $ARGUMENTS
```

After the command completes, report only the line(s) it printed.
