---
description: findterm — find which open Terminal.app / iTerm2 tab holds a word (incl. Claude transcripts) and jump there; the TUI front end; and the gotchas learned building it (Claude TUIs hide text from scrollback, iTerm2 has a different AppleScript model, osascript hangs during a stall, soft single blink).
---

# findterm — search open terminal tabs, jump to one

`bin/findterm` answers "which of my 40 open tabs was talking about Kron?" Plain script, no LLM.
Run interactively it opens **`bin/findterm-tui`**: type to filter live, click a row (or Enter) to
jump. `findterm -l word` = plain list, `findterm word 2` = jump to match #2, several words = AND.
Report card: [`features/findterm-tui.feature`](../../features/findterm-tui.feature).

## How it works

1. **collect()** — one `osascript` dump of every tab (slow part, ~4 s for 47 tabs), done once.
   - Terminal.app: `history`, `processes`, `tty`, `busy` per tab.
   - iTerm2: every window → tab → **session** (split panes) → `contents`, `tty`, `is processing`.
   - Each app is only queried `if application "X" is running` — findterm never launches one.
2. For tabs running Claude Code: read `~/.claude/sessions/<pid>.json` → sessionId →
   `~/.claude/projects/*/<sid>.jsonl`, and search the dialogue + the `/rename` name.
3. **match()** — in-memory filter, so the TUI re-filters on each keystroke with no new osascript.
   Ranking: session-name match → working-directory match → most hits.
4. **jump** — raise window, select tab/pane, `activate`, then **one soft blink**.

## Gotchas (each cost a wrong turn)

1. **A TUI's scrollback is nearly empty.** Claude Code redraws in place, so Terminal's `history`
   holds little of the chat. Search the session transcript JSONL instead. Skip `isMeta` records
   and `<system-reminder>` text, or every tab "mentions" every skill name.
2. **iTerm2 is a different object model.** No `history`, no `processes`: use `contents of session`
   and get process names from `ps -t <tty>`. Tabs contain **sessions** (panes), so address a hit
   as `tab.session`. A Terminal-only script silently finds *nothing* in iTerm2 — that was the bug.
3. **Blink politely.** The first version flashed full red (`{40000,0,0}`) three times. Esa: once,
   less bright. Now `{14000,3000,3000}` for 0.3 s, then the saved colour is restored.
4. **"findterm is stuck" was the Mac, not findterm (2026-12-10).** `osascript` printed its answer
   and then never exited; even plain `ps` hung. That is a system stall (see
   [windowserver-watchdog-logout](windowserver-watchdog-logout.md)). Test: `findterm -l word` —
   if the *list* hangs, it's the machine; if only the jump hangs, it's the jump code. It recovered
   by itself minutes later.
5. **`pgrep -x iTerm2` can miss iTerm2** while it is running. Ask AppleScript
   (`application "iTerm2" is running`) instead of trusting a process-name match.
6. **Word-start matching**: "vedic" must not hit "Ayurvedic"; strip URLs and the bash
   "default shell is now zsh" banner, or they match everything.

## TUI rules learned the same week

The full set lives in the **[TUI rulebook](tui-rulebook.md)**; the ones findterm taught:

- **Mouse in a TUI = SGR reporting**: enable `DECSET 1000` + `1006`, parse `ESC[<b;x;yM`. Wheel
  scrolls; clicking either line of a result jumps.
- **TUI colour rule (codified 2026-12-11): detect the terminal, pick the depth.** Every TUI
  here builds colours with `fg()/bg()` from [`bin/_termcolor.py`](../../bin/_termcolor.py):
  `TERM_PROGRAM=iTerm.app` → 24-bit; `TERM_PROGRAM=Apple_Terminal` → nearest xterm-256 colour,
  **even if `COLORTERM=truecolor`** (it is often inherited from an iTerm parent shell and lies).
  Unknown terminals trust COLORTERM. Override: `FINDTERM_COLOR=truecolor|256`. Never hand-write
  `ESC[38;2;…` in a new TUI.
- **Terminal.app can't render 24-bit colour.** A shell that inherits `COLORTERM=truecolor` (e.g.
  launched from an iTerm shell) makes TUIs paint garbage blocks and garble typing. Launch with
  `TERM=xterm-256color` and COLORTERM unset. Restore ONE session and screenshot it before the rest.
- **Width**: read `stty size </dev/tty`, not `tput cols` in `$(...)` —
  [terminal-width-detection](terminal-width-detection.md).

Related: [session-content-search](session-content-search.md) (`ssearch`, searches *closed*
sessions' dialogue; findterm searches *open* tabs).
