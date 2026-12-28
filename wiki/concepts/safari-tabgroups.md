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
| Empty | Safari start page (`favorites://`) | remove |
| Dead end | stuck bot check, finished login | remove |
| AI conversation | Google AI Mode (`udm=50`) | keep |
| Search | a search result page, often with an AI Overview | save the answer, then decide |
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
- **Shortcuts:** Open Tab Group, Move Tabs to Tab Group, Delete Tab Groups, Create Tab Group exist
  (`SafariSwift.framework` actionsdata). Not used so far.
- **Never write SafariTabs.db.** Safari has it open and iCloud syncs it.

Used for real 2026-12-26: 30 empty tabs removed across the groups, then every tab compared by id.

## Why tabs vanish
A window's own tabs belong to no group. Switch that window to a Tab Group and they go out of sight; close it while
the group is showing and they can go with it. Safari's recently-closed list may no longer have that window.
- `bin/session-checkpoint` (runs after every Claude reply) also saves the tab list, at most every 15 minutes, to
  `~/.local/state/tabgroups/snapshots/`. `tabgroups lost` lists pages in a snapshot that are open nowhere now.
- Real cure: File ▸ *New Tab Group with N Tabs* turns the window's tabs into a group, which survives closing.

## Moving without reloading
A tab's context menu has *Move to Tab Group*, reachable by `AXShowMenu` on the tab (identifiers `MoveTabTo<name>TabGroupMenuItem`).
The tab keeps its database id, history and sleep. About one second each. Safari rebuilds the tab bar after every move, so
re-read it each time; accessibility may list tabs right to left. Tabs cannot be multi-selected this way.
**Order trap:** in a window with pinned tabs, accessibility lists the ordinary tabs, then the pinned ones, then the tab
in front, wherever that one really sits. AppleScript counts pinned tabs first. Titles lose a leading "The" or "Dr.".
Many tabs share a title, so compare addresses after each move. A loose tab gets a new database id when it enters a group.

## Making a group
With the sidebar open: toolbar `NewTabGroupButton` ▸ `NewEmptyTabGroupMenuItem`, then the name field in the sidebar row has
focus and accepts AXValue + AXConfirm (`tabgroup-ax create`). An open sidebar also **hides the picker button**, and
setting AXSelected on a sidebar row does not switch groups, so the tool closes the sidebar of its own window, switches,
and opens it again. Shortcuts' Create Tab Group action: `shortcuts sign` refuses it ("unsupported features").

## Rules learned
- **Changing a group opens a Safari window for a moment.** Never while someone is watching something.
  `tabgroups` refuses when `pmset -g assertions` shows `WebKit Media Playback` (type is
  `PreventUserIdleSystemSleep`, not a display assertion).
- Keep the `#part` when comparing addresses: in Gmail it names the message.
- Pinned tabs come first in an ungrouped window and count as its tabs; remove from the end.
- Create first, confirm, then remove the original.
- A front page on a rarely used site may be the thing that was saved. Do not call it a front door.
- **Blank `url` does not mean empty.** Local files and pages that never finished loading have a blank column and
  their address in `extra_attributes.LocalURL`. The first version would have called 38 such tabs empty.
- **Opening a group loads its front tab**, so that page can move on (a login page, an expired film). Old addresses
  are in the saved list (`exported/tabgroups/all-tabs-*.json`).
- **A closed window can linger** in Safari's list, hidden, with no tabs. Skip windows with no tabs.
- **Sleeping tabs have no page process.** AppleScript's hidden `pid` property is 0 for them: 4 of 955 were awake.
- **Google AI:** an AI Mode tab usually reloads its saved, dated conversation, but one from May came back
  blank twice. An AI Overview is written again on each load.
- YouTube `&t=` is where watching stopped; keep the furthest copy.
