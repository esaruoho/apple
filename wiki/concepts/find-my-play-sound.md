---
description: Locate any Find My device (make it play its sound) from the terminal (findme / findmy / findwife / find<key>) by pressing Find My.app's own buttons over the Accessibility API — no dictionary, no iCloud API, names kept private.
---
# Find My: play a sound from the terminal

Type `findme` (or `findmy`) and Find My makes your iPhone play its sound so you can locate it. `findwife` does the same for your wife's. Any
`find<key>` works once `<key>` is mapped to a device.

## The problem
Find My.app has **no AppleScript dictionary** (`sdef` → error -192), **no device URL scheme**
(`findmy://` only opens the app), and **no text input** (no search field, no type-select). The
older `bin/find-my` could therefore only switch tabs and the card called row selection
"impossible".

## The breakthrough: AX, not System Events
The SwiftUI tree *is* fully exposed to Accessibility — device rows are `AXStaticText` with an
`AXPress` action. What failed was **System Events**: one Apple Event per element, so a deep walk
timed out and **crashed Find My twice** (2026-12-09 `.ips` reports). Calling `AXUIElement`
directly from a tiny Swift binary reads the whole tree in **~0.1 s**.

The flow (`bin/findmy-ping.swift`), each step polled with a bound:

| Step | Element | Match |
|---|---|---|
| 0 | stale info popover | `AXPopover` → `AXCancel`, else press `PopoverDismissRegion` |
| 1 | Devices tab | `AXRadioButton` desc `Devices` |
| 2 | device row | `AXStaticText` desc `<name>` or `<name>, …` |
| 3 | info button | `AXButton` desc `More Info` |
| 4 | panel check | `PrimaryLabel` desc == `<name>` (retry 2 once if not) |
| 5 | sound | `AXButton` desc `Play Sound,<state>` → press |

## Safety rules (each learned the hard way)
- **Exact labels only.** Play Sound, *Erase This Device* and *Remove This Device* share the
  identifier `FMPlatterButton` — matching by id could erase a phone.
- **Verify the panel title** before pressing: a previous device's open panel still exposes its
  own Play Sound, which would locate the *wrong* phone.
- **An open popover hides the tab bar** — dismiss it first, or the run aborts.
- Any missing step **aborts (exit 3), never guesses**. `--dry-run` goes to step 5 without pressing.
- Needs the **Accessibility** grant for the calling app (iTerm etc.); exit 4 says so.

## Private names, public mechanism
The repo is public, so device names live only in `~/.config/findmy/devices`:
```
me=<your Find My device name>
<name>=<their device's Find My name>     # e.g. wife → findwife
```
`bin/find-device` is the one body; `findme findmy findphone myphone iphone findwife` (and any personal ones) are symlinks
to it. Key = command name minus `find` (`my/me/phone` → `me`). Unknown key in a terminal →
lists Find My's devices (`findmy-ping --list`), asks for a number, saves it.
New person: `ln -s find-device bin/find<key>`, run it, pick.

## Files
- `bin/findmy-ping.swift` — AX driver (compiled by `find-my` to `~/.cache/apple/findmy-ping`)
- `bin/find-my` — `ping [key|name] [--dry-run]` branch + key lookup + prompt
- `bin/find-device` + symlinks — the `find<key>` commands
- `features/find-my.feature` — report card

## The general lesson
"No dictionary, no URL, no text field" does **not** mean "not automatable". Probe the AX tree
with a direct `AXUIElement` dumper before declaring a ceiling; System Events slowness is a
transport problem, not an app limit. Related: [automation-tiers](automation-tiers.md),
[app-probe](app-probe.md).
