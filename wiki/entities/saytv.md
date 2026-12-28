---
description: SayTV — say a word on the Mac, the living-room Apple TV draws it (tvOS app + bin/saytv)
---
# SayTV

Say "circle" and the Apple TV shows a circle. A tvOS app in `saytv/`, driven from the Mac by
[`bin/saytv`](../../bin/saytv). Card: [`features/saytv.feature`](../../features/saytv.feature).
Setup and commands: [`saytv/README.md`](../../saytv/README.md).

## Shape of it

- **The TV cannot listen.** The tvOS SDK has no Speech framework and apps get no microphone. The Mac
  hears the word (`host/host-listen`, on-device) and sends text.
- **One GET carries the word:** `http://<tv>:8765/say?text=red%20circle`. `/state` reads the screen.
  Any sender works: the Mac command, a Shortcut ("Get Contents of URL"), Siri running that Shortcut.
- **The app owns the vocabulary** (`SayTVCore.swift`). Senders pass whole transcripts; the last shape,
  colour or "clear" word wins.
- **Found by Bonjour** (`_saytv._tcp`); the address is remembered in `~/.config/saytv/host`.
- **Opened from the Mac** with `xcrun devicectl device process launch` (same route as iPhone apps,
  see [iphone-app-launch-devicectl](../concepts/iphone-app-launch-devicectl.md)). The TV must be paired
  with Xcode once.

## Things that cost a wrong turn

- `dns-sd` never exits and buffers its output to a pipe, so a bounded read gets nothing. Give it a
  pseudo-terminal (`pty.openpty()`), then SIGTERM.
- A Mac **.app** that advertises Bonjour is held back by the "find devices on local networks" prompt
  until allowed; port 8765 still answers on localhost. A bare command-line binary is not asked.
- `Commands` does not exist on tvOS: `AppHelpCommand` in `shared/SupportHelp.swift` is `#if !os(tvOS)`.
  On the TV, Help lists `SupportLinks` as text (a TV has no browser).
- No tvOS simulator is installed. The Mac preview (`SayTVPreview.app`, same Swift files) stands in;
  `--render "<words>" out.png` writes a frame to look at.

Related: [AppleTV](../devices/AppleTV.md).
