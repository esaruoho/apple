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

## When are WindowServer's Mach ports released? (2026-12-08 test)
Each app that draws on screen gets a connection to WindowServer, and every window, surface (IOSurface), event stream and so on is a Mach port held in WindowServer. They are released when the app closes that window/surface, or all at once when the app process exits (the kernel turns the app's end into a dead name and WindowServer is notified and frees its side).
Test: before 10351 → TextEdit launched in background 10563 (+212) → after TextEdit gone 10362 (+11, noise from other apps). So release works normally on app exit.
A real leak = the count only climbs over days, never coming back down when apps quit. Two ways that happens: (1) a long-running app keeps making windows/surfaces without freeing them (its own leak — quitting that app releases them), (2) a WindowServer bug that forgets to free (only logout/reboot releases them). ws-snapshot's ws_ports column shows which shape we are in.
| 16:46 | 2d 4h38 | none | real 5.30 GB (from 5.40), ports 10854 (+580 in 66 min), pageins +2268, swap 15.3 GB (from 17.9) | same; ports climbing — watch |
| 18:46 | 2d 6h38 | none | real 5.46 GB, ports 10776 (flat), pageins 66555 (+3.4k/2h), swap 16.9 GB; Terminal 1.7 GB, Sublime 6.0 GB | same |
| 20:56 | 2d 8h48 | none | real 5.54 GB (slow +), ports 11790 (+1000/2h), pageins 70366 (+3.8k), swap 16.5 GB; LOAD 22 (syncthing 70%, 2x CGPDFService 58%, kernel_task 49%) | same, but heavy pressure — sampler rows slipping (last 20:37) |
| 22:46 Dec 8 | 17 min (RESTARTED 22:29) | new shutdown_stall 22:29:16 (the restart) | WS real 2.07 GB fresh, swap 0.2 GB | reset; stall episode ~22:15-22:25 before restart, lead-up in ws-snapshot.tsv |
| 00:46 Dec 9 | 2h17 | none | WS real 5.00 GB (2.07 at boot → back to pre-stall level in ~2 h), ports 7234, swap 5.8 GB; Sublime 5.9 GB again | worse-trend: WS refilled fast after restore |
| 02:46 Dec 9 | 4h17 | none | WS real 4.99 GB (flat), ports 7326, swap 5.6 GB, idle 2h21 | same — plateaued |
| 04:46 Dec 9 | 6h17 | none | WS real 4.98 GB, ports 7341, swap 5.5 GB, idle 4h22 | same — flat |
| 06:46 Dec 9 | 8h17 | none | WS real 4.99 GB, ports 7426, swap 5.1 GB, idle 6h22 | same — flat |
| 08:46 Dec 9 | 10h17 | none | WS real 5.00 GB, ports 7461, swap 5.0 GB, idle 8h22 | same — flat |
| 10:46 Dec 9 | 12h17 | none | WS real 4.99 GB, ports 7423, swap 5.0 GB, idle 10h22 | same — flat |

## 2026-12-09 12:15 — correction: the monitoring was watching build-up, not the stall
- Checked the 5-min `ws-snapshot` rows from 21:04 to 22:24 on Dec 8. The stall (~22:15-22:25) left no mark: WS memory ~5.6 GB, ports ~11.2k, threads 20-23, the same as every row for hours before. The first changed row is 22:24:53 (memory 2034 MB = WindowServer already restarted).
- The unified log for 22:05-22:30 has no watchdog/hang/unresponsive line for WindowServer, only the routine "Clearing datagram buffer" lines seen all evening.
- So "clean" in the table above meant "no crash report and memory flat". It never measured whether WindowServer was answering.
- **New: `bin/ws-ping`** asks WindowServer for its window list once a second and times the reply — the main-thread responsiveness that stalls. Output `~/Library/Logs/ws-ping.tsv`: SLOW row for any reply over 250 ms; MIN summary each minute with max_gap_ms, so a reply that never comes still shows as a gap. `ws-snapshot` stays as context.
- Not proven yet: no stall since it started. Test = the next Cmd-Tab freeze; note the time.
| 13:07 Dec 9 | 14h38 | none | ws-ping: first SLOW replies 13:04 1343 ms, 13:05 708 ms, 13:06 666 ms (none in prior 49 min, p50 ~3-4 ms); load 11; WS 5.1 GB, ports 7892 | worse — wobble starting |

- **2026-12-09 14:22** — swap jumped 7.0 → 17.5 GB between 13:08 and 13:23 (now 18.2 of 19.5 GB), the same time the slow pings began (13:04–13:47, worst 1854 ms at 13:34). Quiet since 13:47: p50 3 ms, no SLOW rows. WindowServer 5.3 GB / 8,661 ports, load ~9. Biggest users: sublime_text 5.9 GB, WindowServer 5.3 GB, Safari + WebKit ~4 GB. Swap is now near the Dec 8 pre-stall level (20–21 GB).
- **2026-12-09 15:07** — worse: 8 SLOW since 14:22, worst 2336 ms (14:39), max gap 3.3 s; swap 21.7 GB (Dec 8 stall level), WS 5.5 GB / 9,653 ports, load 11. No WS report.
- **2026-12-09 19:07** — better: 3 SLOW (17:11–17:18, worst 1880 ms), none in 1h49m; but p50 up 3→8 ms, ports climbing 11,033, swap 22.2 GB, load 11. No WS report.
- **2026-12-09 21:07** — better: 1 SLOW in 2h (20:14, 1577 ms, during screen sharing). Between 20:20 and 20:25 WS memory fell 5.9 → 1.76 GB and swap 25.0 → 3.4 GB, same PID 175 (no restart). Coincides with Esa quitting Safari (~20:22) and the AXVisualSupportAgent restart (20:23:12, it had held the mic since screen sharing). Now WS 1.67 GB, ports 8,143, swap 2.7 GB, p50 3.3 ms.
- **2026-12-09 23:07** — same-ish/worse drift: 2 SLOW (22:39 340 ms, 22:50 504 ms), max gap 1.5 s. WS memory back up 1.9 → 5.3 GB between 22:00 and 22:10 (Safari reopened), now 5.8 GB, ports 11,592, swap 5.8 GB, load 5. sublime_text 6.1 GB.
- **2026-12-10 09:07** — worse: 2 SLOW at 08:55 (611 ms, then 2758 ms; gap 3.8 s, longest since the Dec 8 stall). Quiet before and after; p50 back to 2.6 ms. WS 5.8 GB, ports 12,152, swap 7.0 GB (up from 5.6), load 6. No WS report.
- **2026-12-10 11:07** — mixed: replies better (3 SLOW, worst 543 ms, gap 1.5 s), but swap climbing again 7.0 → 11.8 GB, WS 6.0 GB (new high this boot), ports 12,666, load 10. Swap rise preceded yesterday afternoon wobble. No WS report.
- **2026-12-10 17:07** — worse: 3.5 s freeze at 16:42 (gap 4.5 s, longest since the Dec 8 stall), then a 0.3–0.4 s cluster 16:48. Calm since; p50 5 ms. WS 6.1 GB (new high), ports 13,414, swap 12.4 GB, load 7. No WS report.
- **2026-12-10 23:07** — worse then eased: 21 SLOW 21:07–22:48, worst 3385 ms (21:51, gap 4.4 s), 1952 ms 21:32, 1089 ms 22:48. Samplers were down until rearm 22:59. Now WS 2.05 GB (down from 6.0), ports 13,282, swap 10.2 GB, p50 1.9 ms, load 6. No WS report.
