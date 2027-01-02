---
description: Canvas.app, an empty screen with one window at a time and a search over every terminal, Claude session, Safari tab and window title. How the curtain works, what the search can read, and the traps.
---

# Canvas: one window at a time

While [`canvas/Canvas.app`](../../canvas/Canvas.swift) runs, only the window you are in is visible. Go to another one
in any normal way (Cmd-Tab, Dock, Cmd-`) and it takes its place. No command is needed. Build: `canvas/build.sh`.

| Keys | What happens |
|---|---|
| ⌃⌥⌘0 | show everything / back to one window |
| ⌃⌥⌘Space | search box: say what you want to see |
| ⌃⌥⌘⌫ | nothing at all |
| ⌃⌥⌘N | a new terminal |

The dashed rectangle in the menu bar has the same, plus "Open at login". `canvas find <words>` searches in a terminal.

## The curtain
A plain dark window covers each display and sits **directly beneath the window you are in**. Nothing is closed,
hidden, minimised or moved. If Canvas quits, all is as before.

- `NSWindow.order(.below, relativeTo:)` accepts the window number of another app's window. So the curtain moves, not
  the other windows. That needs no permission and does not take the keyboard.
- **Each display has its own curtain and its own window** (`plan()`). What you do on the laptop leaves the TV or monitor
  as it is. A new display starts with its front window.
- **A display in full screen gets no curtain**: there is nothing to hide. `CGSCopyManagedDisplaySpaces` (read-only, no
  permission, not a public call) says which displays are in full screen, also ones you are not on.
- `settle()` decides what the curtain goes beneath. Only the app you are in can change it. A dialog inside its window
  keeps that window visible.
- Cmd-` sends no notice to other apps, so Canvas looks at the window order about three times a second.

What did not work:
- **One window for the whole Mac.** With a Terminal in front on the laptop, the curtain also covered SayTV on the Apple
  TV: a blank page (2027-01-02).
- **Covering everything, then lifting the window above the curtain.** macOS may refuse the lift, and then the window
  you are working in is covered too. This happened on 2027-01-01.
- **Starting it with a command in the terminal.** Esa: "the command can't be something i run on the terminal."
- **Hiding apps** (⌥⌘H) brings back all of an app's windows; **minimising** means dozens of animations and a full Dock.

Notifications still appear; turn on a Focus for those.

## What the search reads
- **Terminal, iTerm2:** the scrollback and the whole conversation of a Claude session (findterm's reader and matcher).
- **Safari:** title and site of every tab in an open window. Page text only for the tab in front of each window, and
  for tabs that were in front at an earlier look. A background tab is never asked, because that can
  [reload a sleeping tab](safari-tab-power.md). Tabs in Tab Groups that are not open: `tabgroups find`.
- **Other apps:** window titles only. Needs Accessibility.

Page text is kept in memory and never written to disk.

Permissions, asked once: Accessibility (other apps' windows), Automation for Terminal and Safari.

## Checks that leave the screen alone
`bin/test-canvas`; `CANVAS_TEST=rules` (run by the build); `CANVAS_TEST=order` (invisible curtain, prints
what is above it); `CANVAS_TEST=shot:<png>` (draws
the search box off screen). The `shot` check found rows that did not change while typing: in a `ForEach`, an extra
`.id(index)` makes SwiftUI keep the old row.
The first `shot` version took the keyboard for half a second and swallowed a few letters. Test windows must never
become key.
