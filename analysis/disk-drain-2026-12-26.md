# Disk drain and restarts, 2026-12-26

Status at 16:05: steady at about 86 GB free. Prime suspect Spotlight (`mds_stores`), not proven.

## Measured
- Free space history (disk-valve): 84.9 GB at 15:07, 9.6 at 15:24, 117.9 at 15:31, 0.1 at 15:36, 85.1 at 15:44, 1.5 at 16:00.
- disk-drain-watch: 119.6 GB at 15:49, 0.1 GB at 15:54. First 24 GB went in under 10 s.
- User processes do not explain it: fileproviderd wrote 1.69 GB in the first capture, then little.
- `disk-valve why`: nothing in the home folder grew by over 0.5 GB between 15:34 and 16:02.
- Boots at 15:17, 15:28, 15:38, 15:56. The first three resets are logged as `btn_rst` (power button).
  The last was a kernel panic: watchdogd made no check-in for 90 s.
- Swap was 0 and there were no APFS snapshots at 16:04 (after the reboot; not known during the drain).

## Why Spotlight is the suspect
- macOS filed a disk-write report on `mds_stores` after each of the 15:17, 15:28 and 15:38 boots (2.2 to 2.4 GB each).
- The 15:38-15:51 report overlaps the drain; its heaviest stack is an index merge (`si_mergeIndex`, `compaction_runLoop`).
- `mdutil -s` now says "Index is read-only" for the Data volume.
- It runs as root, so disk-drain-watch without sudo could not see it.

## Gap
The reports show about 2.4 GB written, not 119 GB. Something allocated the rest. Proof needs root.

## Also writing (real, but not the 119 GB)
- fileproviderd (iCloud): 8.6 GB in 6 minutes at 15:40-15:46; 2.1 GB in 2.5 minutes at 16:00-16:02.
- mediaanalysisd (Photos): 77 MB in 20 s just after boot.
- Syncthing: retrying failed deletes in comms every minute.

## Next
1. `sudo du -shx /System/Volumes/Data/.Spotlight-V100`
2. `sudo ~/work/apple/bin/disk-drain-watch 60` to catch the next drain as root.
3. If confirmed: erase and rebuild the index, or turn indexing off. Not done; needs Esa's OK.

## Outcome (added 2026-12-27): it was Spotlight
- Esa turned indexing off at 16:38 (`sudo mdutil -i off /System/Volumes/Data`). Free space went from 1.7 GB to 352 GB in about 3 minutes and stayed there.
- `mdsync` (root) was running through the 16:23-16:25 drain. The index was runaway/corrupt; its size was never measured before macOS cleared it.
- What first broke it is unknown. `~/.claude` is an unlikely cause (5.9 GB, hidden folder).
- Full record: `~/work/convey/analyses/2026-12-26-laptop-disk-to-zero.md`. Guarded restart: `spotlight-on-guarded.sh`, same folder.
