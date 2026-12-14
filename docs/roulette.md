---
layout: default
title: roulette — 34 sessions open, let the wheel pick which to read
---

# Roulette: 34 sessions open, let the wheel pick

[← Back to home](./)

At one point today I counted 34 Claude Code sessions running across my Terminal and iTerm2 windows.
Each one was off working on something: archive extraction, an Arduino explanation, a Bloch-wall
watcher, a science collaboration workbench. Each had something like 10,000 lines of scrollback
waiting for me.

Having that many isn't the problem. The problem is choosing. With 34 equally valid tabs, choosing
which one to read first turns into a decision you put off, and putting it off makes things worse:
you hover, you flick between windows, and you end up reading none of them properly.

So I stopped choosing.

## The tool

`roulette` is a small script in my [apple](https://github.com/esaruoho/apple) repo. Run it, and it
brings a random Terminal.app or iTerm2 tab to the front, every window, every tab, every split
pane, and blinks it once in a soft dark red so your eye lands on it.

```
roulette           any tab or pane
roulette --agents  only AI sessions: Claude, Codex, Gemini, Copilot, aider, opencode
roulette -l        list the candidates instead of jumping
roulette --reset   start a fresh round
```

A spin looks like this:

```
🎰 Terminal ttys002  [claude]  bloch wall watch and agent status  ~/work/merlib-dump/science-collab   (32 left this round of 33)
```

It tells you which app the tab is in, what's running there, the session's name (if you renamed it
with `/rename`), and the folder it's working in. Then it takes you there.

## Shuffle bag, not dice

Pure randomness is subtly wrong here. Roll dice 34 times and some sessions come up three times while
others never do, which is exactly the neglect I was trying to fix.

So roulette uses a **shuffle bag**: every tab comes up once before any tab comes up again. It
remembers what you've already visited in `~/.cache/roulette-seen.json`, and the counter tells you
how far through the round you are. When the bag empties, a new round starts. That way you're sure to
get to every session, in a random order.

## How it finds the tabs

It's plain Python and AppleScript with no LLM involved. One AppleScript call lists every Terminal.app
tab and every iTerm2 session with its tty. Listing 35 tabs takes about two seconds. Then `ps -t <tty>`
tells it what's running in each one.

One detail: Gemini CLI and Copilot CLI don't show up as `gemini` or `copilot` in the process
list. They show up as `node`. So roulette looks at the full command line, and when the program
is a runtime (`node`, `bun`, `python`), it looks at the *script* that runtime is running. Only the
program counts, never its arguments, so `vim gemini-notes.md` doesn't accidentally get labelled a
Gemini session.

It skips the tab you run it from, since sending you to the tab you're already in would be silly.

## One click in the menu bar

You don't even have to type it. The AppleToolbox menu-bar app puts a 🎲 right next to its 🧰.
Click it and a random tab comes forward, with no menu to open first. It's the same round
as the command, so the button and `roulette` in a terminal take turns from one deck.

One catch: on a MacBook with a notch and a full menu bar, macOS places a brand-new
menu-bar icon *under the notch*, where you can't see it. The dice landed there at first.
The fix is to give the icon a name and set its starting position just left of the 🧰.
If you ⌘-drag it somewhere else, macOS remembers.

The first click makes macOS ask whether AppleToolbox may control Terminal and iTerm2. Allow
it once and it just spins after that.

## One honest correction

The first version I had built only picked Claude sessions, because that's what the 34 tabs
mostly were. But the request was "a random Terminal or iTerm2 window", any of them. Narrowing it
quietly was a mistake, so the default is now *every* tab, and `--agents` is there when you want
only the AI ones.

## Reuse, not reinvention

Roulette has a sibling: `findterm`, which searches every open tab's scrollback (and Claude's full
transcripts) for a word and jumps there. Roulette is what you use when you *don't* have a word in
mind. Rather than copy findterm's jump-and-blink code, roulette imports it, so there's one
implementation of "bring this tab forward, blink once", and both tools behave the same way.

## Why bother

When you're running a lot of agents in parallel, reading what they did becomes the bottleneck,
and deciding what to read next is part of that. A coin flip removes the decision. You read the
tab in front of you properly, spin again, and over a round you've seen every session.

It's a single click on the 🎲, or one word in a terminal, and it would work just as well on a
Loupedeck key or a global hotkey. Press it, read, press again.

## Related
- [findterm: find the terminal tab, jump back into it](./findterm) (the sibling; shared jump/blink code)
- Source: [`bin/roulette`](https://github.com/esaruoho/apple/blob/main/bin/roulette) · report card: [`features/roulette.feature`](https://github.com/esaruoho/apple/blob/main/features/roulette.feature)
