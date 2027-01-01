---
description: Why Sublime Text used gigabytes and stalled the Mac (hundreds of windows, not hundreds of files), the one setting that fixes it, and bin/shelf, the newest-first list of every file that was open.
---

# Sublime Text and the shelf

## What was wrong
On 2027-01-01 Sublime reopened **302 windows** holding 418 tabs at every launch. The files were only 10 MB.
The weight was the windows. In the 2026-12-01 memory report Sublime held 5.5 GB and WindowServer 4.5 GB
([the HID Stall](windowserver-watchdog-logout.md)).

- On the Mac, `open_files_in_new_window` is `"finder_only"`: every file opened from Finder or `open` gets its own window.
- `hot_exit` brings every one of them back at the next launch.

## What fixes it
`shelf install` sets `"open_files_in_new_window": "never"`, so files open as tabs in one window, and links
`sublime/shelf_plugin.py` into Sublime. The plugin logs each file you look at and keeps at most 40 clean tabs
(`shelf_max_tabs`, `0` = no limit), closing the one unused longest. It never closes a tab with unsaved text or one
whose file is gone.

`shelf trim` makes the saved session light: one window, every unsaved tab, the 20 newest others. It needs Sublime to
be closed, and backs the session up first.

Measured with 65 tabs in one window: 376 MB.

## The shelf
`shelf` lists every file newest first and shows it beside the list, without Sublime. `shelf -l`, `shelf open <words>`,
`shelf done <words>`, `shelf unsaved`. The list, the copies of unsaved text and the backups are in
`~/.local/share/shelf/`. They are private: never commit them.

"Newest" means last opened. Files taken from the old session are ordered by when their window was made.

## Undo
Quit Sublime, then copy both files from `~/.local/share/shelf/session-backups/<time>/` back to
`~/Library/Application Support/Sublime Text/Local/`. Remove the two lines from Sublime's settings.

## Session file facts
- JSON in `Local/`. `Auto Save Session` and `Session` can differ; the tool writes both.
- A buffer with a `contents` key has unsaved text. That is the only copy, so never drop one.
- Each window also carries its own file history, which made most of the 8 MB session file.
