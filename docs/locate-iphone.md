---
layout: default
title: Locate your iPhone from the terminal — Find My, automated
---

# Locate your iPhone from the terminal

[← Back to home](./)

Type `findme` and Find My locates your iPhone by making it play its sound. Every other device gets
its own command: `findwife`, for example, locates your wife's iPhone.
No Shortcut, no Siri, no browser tab on icloud.com: the Mac presses the **Play Sound** button in
Find My.app for you, in about two seconds.

## Find My was supposed to be unautomatable

Find My.app gives automation nothing to work with:

- **No AppleScript dictionary.** `sdef /System/Applications/FindMy.app` fails with error -192.
- **No URL for a device.** `findmy://` opens the app and nothing more.
- **No text input.** No search field and no type-to-select in the list.

An earlier version of this tool could only switch to the People, Devices or Items tab. Its
report card said that selecting a specific device was **impossible**.

## It wasn't. The way in was the problem.

Find My's whole interface *is* visible to the Accessibility API. Each device row is a
pressable element. What failed was **System Events**, the usual way scripts reach Accessibility.
It sends one Apple Event per element, so reading Find My's window that way timed out, and a
deep read **crashed Find My twice**.

A tiny Swift program that calls `AXUIElement` directly reads the same window in **0.1 seconds**.
From there the job is five presses:

1. Close any device panel that's already open (it hides the tab bar).
2. Press **Devices**.
3. Press the row with your device's exact name.
4. Press **More Info**.
5. Check that the panel's title is that device, then press **Play Sound**.

## Two rules that keep it safe

- **Press by label, never by ID.** In Find My, *Play Sound*, *Erase This Device* and *Remove
  This Device* all share the same internal ID, `FMPlatterButton`. The tool only presses a button
  whose label begins `Play Sound,`.
- **Check the panel title before pressing.** If another device's panel is still open, its Play
  Sound button is still on screen. Pressing that one would make the *wrong* phone play its sound.

If any step isn't found, the tool stops and presses nothing further. `--dry-run` goes all the
way to Play Sound without pressing it, so you can test it without any phone making a sound.

## Your device names stay on your Mac

The repo is public, so it contains no device names. They live in a private file,
`~/.config/findmy/devices`:

```
me=<your device's name, exactly as Find My shows it>
<name>=<their device's name, exactly as Find My shows it>
```

Each line is a short name, `=`, and a device's name as Find My lists it. Each `find<something>`
command is the same script under a different name: it drops `find` and looks up what's left.
`findme` and `findmy` look up `me`. `find<name>` looks up `<name>`, so `findwife` looks up
`wife`. If a short name isn't in the file yet, it lists the devices Find My shows, asks you for a
number, and saves your answer. You don't have to edit the file by hand.

To add someone: `ln -s find-device bin/find<name>`, then run `find<name>` once and pick their device.

## The lesson

"No dictionary, no URL, no text field" does not mean an app can't be automated. Before you call
it a dead end, read its Accessibility tree with a direct `AXUIElement` dump. Slow System Events
is a problem with the way in, not a limit of the app.

**In the repo:**
[`bin/findmy-ping.swift`](https://github.com/esaruoho/apple/blob/main/bin/findmy-ping.swift) ·
[`bin/find-my`](https://github.com/esaruoho/apple/blob/main/bin/find-my) ·
[`bin/find-device`](https://github.com/esaruoho/apple/blob/main/bin/find-device) ·
[wiki page](https://github.com/esaruoho/apple/blob/main/wiki/concepts/find-my-play-sound.md) ·
[report card](https://github.com/esaruoho/apple/blob/main/features/find-my.feature)
