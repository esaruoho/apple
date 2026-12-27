---
description: Free space vanishes and `du` can't explain it — check Spotlight's hidden, root-only index first. A broken index filled the disk to 0 and crash-looped the Mac; turning indexing off freed about 300 GB in 3 minutes.
---

# Spotlight index runaway: the disk fills and nothing explains it

A broken Spotlight index can eat hundreds of GB. It lives in `/System/Volumes/Data/.Spotlight-V100`,
which only root can read, so `du`, Finder and `disk-valve why` all miss it.

## Symptoms

- Free space drops by tens of GB in minutes, then partly returns after a restart.
- `df` says the disk is full, but folder sizes add up to far less.
- `mdsync` or `mds_stores` is busy, and macOS files disk-write reports on `mds_stores` in
  `/Library/Logs/DiagnosticReports`.
- At 0 GB free, the Mac freezes or panics. The rebuild then starts again after the reboot.

## Check

```bash
df -h /System/Volumes/Data                        # free space now
sudo du -sh /System/Volumes/Data/.Spotlight-V100  # index size: normally a few GB, maybe tens
pgrep -lx mdsync                                  # is an index sync running?
mdutil -s /System/Volumes/Data                    # indexing on, off, or "read-only"
```

**Measure the index before turning it off.** macOS clears it, and then the proof is gone.
To catch a drain live, run `sudo ~/work/apple/bin/disk-drain-watch 60`. Without `sudo` it cannot see
Spotlight at all: a `?` next to `.Spotlight-V100` means "not measured", not "small".

## Stop it

```bash
sudo mdutil -i off /System/Volumes/Data
```

This deletes only the search index, never your files. If the command seems stuck, `mdsync` may still be
running: `sudo killall -9 mdsync`.

**While indexing is off,** `mdfind` returns nothing, with no error. Finder search, Smart Folders and the
[Finder-tag tools](finder-tag-pipeline.md) stop finding things. Check `mdutil -s` before believing an empty result.

## Turn it back on safely

1. System Settings → Spotlight → **Search Privacy…** → add `~/work`, the largest pile of files.
   Tags on files in there will no longer trigger `tag-watcher` or `convey tagsweep`.
2. Run the guarded start and keep the window open until it says **SETTLED** (at least 20 minutes):

```bash
sudo bash ~/work/convey/analyses/spotlight-on-guarded.sh
```

It needs 200 GB free to start. It turns indexing off again if 40 GB of free space is lost, free space falls
below 150 GB, the index passes 30 GB, or `~/work` is not excluded. The script is local to the laptop
(not in git). As of 2026-12-27 it has not been run for real.

## The incident, 2026-12-26

| Time | What happened |
|---|---|
| 15:17–16:34 | Six restarts: power-button resets and kernel panics |
| 15:49–15:54 | Free space 119.6 → 0.1 GB; the first 24 GB went in under 10 s |
| 16:23–16:25 | 120 → 7 GB, with `mdsync` running throughout |
| 16:38:43 | Indexing turned off |
| 16:41:46 | Free space 1.7 → 352 GB, and it stayed there |

**Certain:** turning Spotlight off ended the drain and the crash loop. The space came back within 3 minutes.
About 85–90 GB of that was the usual rebound after a drain; the other 260 GB or so had been missing for longer.

**Not certain:** the index was never measured while it was big. The best explanation is a corrupt index whose
interrupted rebuilds left unfinished copies behind. What first broke it is unknown.

**Wrong suspects:** convey, iCloud Drive (`fileproviderd` wrote a lot, but only a few GB), many Claude sessions
at once, and `~/.claude` (5.9 GB, and Spotlight normally skips dot-folders).

## Related

- [Spotlight automation](spotlight-automation.md)
- [Simulator runtime purging](simulator-runtime-purging.md) and [Metal Toolchain purging](metal-toolchain-purging.md): other hidden disk eaters
- Raw notes: `analysis/disk-drain-2026-12-26.md`
