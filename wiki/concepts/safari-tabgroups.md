---
description: Safari Tab Groups from the terminal - how to read them, how to add/remove a tab in a group without keystrokes, and the process for shrinking a huge pile of tabs.
---
# Safari Tab Groups: reading, editing, cleaning

Tool: [`bin/tabgroups`](../../bin/tabgroups) · helper `bin/tabgroup-ax.swift` · tests `bin/test-tabgroups` (fake Safari) ·
card `features/tabgroups.feature`. Database layout: [`safari-export-schema.md`](safari-export-schema.md).

## The idea
Sort by what a tab is *for*, then by subject. Most of a big pile never needs filing.

| Kind | What it is | What to do |
|---|---|---|
| Repeat | same page open elsewhere | keep one copy |
| Empty | start page | remove |
| Dead end | stuck bot check, finished login | remove |
| Old question | a search result page | remove; the search can be run again |
| Front door | home page or inbox of a much-used site | bookmark, remove |
| Page | something to read or keep | file under a subject |

A **pile** is a group named by size ("300 tabs", "Untitled") or a window with no group. A **subject** group
is named by topic. Repeats across two subject groups are left alone: that is filing.

## The process
1. `tabgroups`: see subjects and piles.
2. `tabgroups plan --open`: numbered lines, "REMOVE from X" / "CREATE in Y, REMOVE from X". Changes nothing.
3. Tick lines on the page, copy the command. `tabgroups apply safe` = repeats and empty tabs only.
4. Without `--yes` it only prints. With `--yes` it works through Safari, 25 lines at a time unless `--max`.
5. `tabgroups undo N --yes` reopens the last N removed. Page history inside the tab is not restored.

## What macOS offers
- **AppleScript:** no Tab Group in the dictionary. But `make new tab` and `close tab` act on whichever
  group the window is showing, so the only missing piece is switching the window.
- **Switching:** toolbar `TabGroupPickerButton` accepts AXPress. Its AXIdentifier ends in
  `TabGroup=<name>`, which confirms the switch. AXPress blocks while the menu is open: press from
  another thread, always AXCancel on failure.
- **Shortcuts:** Open Tab Group, Move Tabs to Tab Group, Delete Tab Groups, New Empty Tab Group exist
  (`SafariSwift.framework` actionsdata). Not used so far.
- **Never write SafariTabs.db.** Safari has it open and iCloud syncs it.

Verified on a real group 2026-12-25: opened, one test tab added, seen in the database, removed, group
as before. The full `tabgroups --yes` path has only been run against the fake Safari.

## Rules learned
- **Changing a group opens a Safari window for a moment.** Never while someone is watching something.
  `tabgroups` refuses when `pmset -g assertions` shows `WebKit Media Playback` (type is
  `PreventUserIdleSystemSleep`, not a display assertion).
- Keep the `#part` when comparing addresses: in Gmail it names the message.
- Pinned tabs come first in an ungrouped window and count as its tabs; remove from the end.
- Create first, confirm, then remove the original.
- A front page on a rarely used site may be the thing that was saved. Do not call it a front door.
