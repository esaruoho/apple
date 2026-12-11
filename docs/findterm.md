---
layout: default
title: findterm — which of my 40 terminal tabs was talking about that?
---

# findterm: find the terminal tab, jump back into it

[← Back to home](./)

You have forty terminal tabs open. Somewhere in one of them, an hour ago, you were deep in
something about Kron. Which one? Clicking through tabs to find out takes minutes.

Type `findterm kron`. Every open tab in **Terminal.app and iTerm2** is searched, the matches are
listed, and one click (or Enter) brings that window to the front, selects the right tab and the
right split pane, and blinks it once in soft red so your eye lands on it. You're back where you
were.

## What it searches

- **Every tab and every split pane**, in Terminal.app and iTerm2, including minimized windows.
  It only looks in an app that is already open; it never launches one.
- **The whole scrollback** of each tab, not just what's on screen.
- **Claude Code sessions in full.** A full-screen terminal program like Claude Code redraws the
  screen in place, so the scrollback holds almost none of the conversation. findterm reads the
  session's saved transcript instead, and matches the session's name too.
- **The working directory.** `findterm apple` finds the sessions running in `~/work/apple`.

Matches are ranked: session name first, then folder, then the tab that mentions the word most.
Several words mean the tab must contain all of them: `findterm partco radioduo`.

## Live search

Run interactively, findterm opens a small full-screen search. The tabs are read once, up front;
after that every keystroke re-filters instantly. Click a result or press ⏎ to jump; the mouse
wheel scrolls; ^R re-reads the tabs; Esc quits. It stays open after a jump, so you can hop from
tab to tab. `findterm -l kron` prints a plain list instead, and `findterm kron 2` jumps straight
to match #2.

## Three things building it taught us

1. **A full-screen program's scrollback is nearly empty.** Search what it saved, not the screen.
2. **Terminal.app and iTerm2 are scripted completely differently.** Terminal.app has tabs with a
   `history`; iTerm2 has windows, tabs and *sessions* (panes) with `contents`, and doesn't list a
   tab's processes, so findterm asks `ps` for them. A tool that only speaks Terminal.app finds
   nothing at all in iTerm2.
3. **Be gentle with attention.** The first version flashed the tab bright red three times. Once,
   dim, is enough to find it.

No LLM involved: it's a plain Python script talking to both apps over AppleScript.

**In the repo:**
[`bin/findterm`](https://github.com/esaruoho/apple/blob/main/bin/findterm) ·
[`bin/findterm-tui`](https://github.com/esaruoho/apple/blob/main/bin/findterm-tui) ·
[wiki page](https://github.com/esaruoho/apple/blob/main/wiki/concepts/findterm-terminal-tab-search.md) ·
[report card](https://github.com/esaruoho/apple/blob/main/features/findterm-tui.feature)
