# WindowServer watch — macOS 15.8.3

Baseline: booted 2026-12-06 12:08. Last WindowServer watchdog .spin: 2026-12-02 13:20. Shutdown stalls: 12-05 22:36, 12-06 11:59 (the restart into 15.8.3). Check every hour at :37.

| time | uptime | new WS reports | WS CPU/RSS | verdict |
|---|---|---|---|---|
| 12:33 | 25 min | none | 11% / 118 MB | clean so far |
| 12:55 | 47 min | none | 0.6% / 107 MB | clean |
| 13:55 | 1h47 | none | 0.3% / 60 MB | clean |
| 14:55 | 2h47 | none | 0.6% / 63 MB | clean |
| 15:55 | 3h47 | none | 0.5% / 50 MB | clean |
| 16:55 | 4h47 | none | 0.6% / 68 MB | clean |
| 17:55 | 5h47 | none | 0.7% / 32 MB | clean (load 7.4) |
| 18:55 | 6h47 | none | 0.3% / 77 MB | clean |
| 19:55 | 7h47 | none | 1.0% / 84 MB | clean (load 7.8) |
| 20:55 | 8h47 | none | 0.5% / 49 MB | clean |
| 23:07 | 10h58 | none | 34% / 166 MB | clean (load 11, active use) |
| 23:46 | 11h38 | none | 24-39% / 143-154 MB (6 samples over 30 s) | holding, not climbing in the short run; later readings higher than idle-time lows (32-84 MB) |
| 01:07 | 12h58 | none | 1.3% / 67 MB (idle 78 min) | idle test PASSED: fell back from ~150 MB → no cruft build-up |
| 03:07 | 14h58 | none | 1.0% / 48 MB (idle 3h18) | clean; idle baseline holds |
| 05:07 | 16h58 | none | 0.7% / 51 MB (idle 5h18) | clean |
| 07:07 | 18h58 | none | 0.8% / 51 MB (idle 7h18) | clean |
| 09:07 | 20h58 | none | 45.6% / 157 MB (in use now) | clean; active-use level, matches 23:07 peak |
| 11:07 | 22h58 | none | 0.6% / 77 MB (idle 86 min) | clean; dropped back after morning use |
| 13:07 | 1d 0h58 | none | 46.5% / 149 MB (in use) | clean; passed 24 h, active peak not growing |
| 15:07 | 1d 2h58 | none | 0.8% / 66 MB (idle 44 min) | clean; settled after load-15 spike |
| 16:35 | 1d 4h27 | none | 40% / 159 MB (in use) | clean |

## Interim verdict (2026-12-07 16:35)
28 h on 15.8.3, same WindowServer process (PID 176) since boot, zero freeze reports, zero watchdog/hang lines. Memory rises to ~150-166 MB when in use and falls back to 48-77 MB when idle; the in-use peak is not growing day over day. Survived a load-15 spike. Better so far; the old pattern was a freeze every few days, so call it fixed after ~3 days.
| 19:07 | 1d 6h58 | none (4h window; 17:07 run was queued behind) | 45.7% / 163 MB (in use) | clean; in-use peak flat |
| 21:07 | 1d 8h58 | none | 0.9% / 102 MB (idle 86 min) | clean; idle floor higher than before (48-77) — watch |
| 23:07 | 1d 10h58 | none | 40.2% / 147 MB (idle 5 min) | clean; in-use level unchanged |
| 01:07 | 1d 12h58 | none | 4.1% / 80 MB (idle 2h05) | clean; idle floor back in normal range — 21:07 was a one-off |
| 03:07 | 1d 14h58 | none | 4.1% / 69 MB (idle 4h05) | clean |
| 05:07 | 1d 16h58 | none | 3.4% / 81 MB (idle 6h05) | clean; idle CPU steady ~3-4%, not rising |
| 07:07 | 1d 18h58 | none | 3.4% / 88 MB (idle 8h05) | clean |
| 09:07 | 1d 20h58 | none | 48.1% / 192 MB (in use) | clean; NEW in-use high (prev peak 166) — watch |
| 11:07 | 1d 22h58 | none | 4.0% / 69 MB (idle 72 min) | clean; dropped from 192 back to 69 — the 09:07 high released, no stuck cruft |
| 13:07 | 2d 0h58 | none | 45.6% / 169 MB (idle 8 min) | clean; passed 48 h |
| 15:07 | 2d 2h58 | none | 42.0% / 155 MB (idle 6 min) | clean |

## 2026-12-08 15:32 — swap check (correction)
- Swap: 17.9 GB of 18 GB used (18 swapfiles, created on demand; VM volume has 184 GB free, so it grows rather than runs out). RAM is 18 GB.
- Swapins 33.7 M / swapouts 37.3 M pages since boot = heavy, constant paging.
- **WindowServer's real memory (top MEM, compressed + swapped included) is 5.36 GB**, not the 150 MB `ps` RSS figure this log has been tracking. RSS only counts what is resident, so its idle "drops" were pages going to compressor/swap, not memory being freed. The RSS column above is the wrong metric for build-up.
- Biggest users: Sublime Text 5.7 GB, WindowServer 5.4 GB, Safari + WebKit tabs ~5.6 GB combined, Renoise 0.9 GB.
- From now on, checks record top MEM for WindowServer + swap used.

## What we follow (from 2026-12-08 15:38) — `bin/ws-snapshot`
Every 5 min, one TSV row to `~/Library/Logs/ws-snapshot.tsv` (survives a reboot, so the lead-up to a stall is kept). Columns, and what each one is for:

| Column | What it is | Why it matters for a stall | Baseline 15:38 Dec 8 |
|---|---|---|---|
| ws_mem_mb | WindowServer real footprint (top MEM, incl. compressed) | the true build-up metric | 5403 |
| ws_cmprs_mb | part of it compressed | rising = being squeezed | 416 |
| ws_rss_mb | resident only (the old, misleading metric) | kept for comparison | 196 |
| ws_ports | Mach ports held | port leaks are a classic WindowServer hang cause | 10274 |
| ws_threads | thread count | thread pile-up = blocked work | 22 |
| ws_cputime_s / ws_cpu | cumulative + current CPU | stuck-busy while idle | 18704 s |
| ws_faults / ws_pageins | page faults / pages read back from disk | pageins rising fast = WindowServer waiting on swap → beachball | 60880 |
| gpu_inuse_mb / gpu_alloc_mb | GPU memory in use / allocated (IOAccelerator) | WindowServer's surfaces live here | 4640 / 25405 |
| gpu_dev_util / gpu_rend_util | GPU busy % | saturated GPU = dropped frames | 25 / 23 |
| swap_used_mb / swap_total_mb | system swap | the pressure behind it | 17700 / 18432 |
| mem_free_pct / pressure_level | memory_pressure free %, kernel level (1 normal, 2 warn, 4 critical) | system-wide | 23 / 2 (warn) |
| load1, idle_s, displays | load, seconds since input, display count | context: in use vs idle, display changes | |
| new_ws_reports | new WindowServer/stall/hang reports since last row | the event itself | 0 |

**When a stall happens:** the last rows before it are the evidence; pair them with the `.spin` / watchdog report in `/Library/Logs/DiagnosticReports/`. Stop sampler: kill the `ws-snapshot --loop` process. Sampler runs under this Claude session (not launchd).
