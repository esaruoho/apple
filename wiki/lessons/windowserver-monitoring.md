---
description: How to monitor WindowServer properly before a stall (real footprint, ports, pageins, GPU, swap via bin/ws-snapshot) — and the mistakes of the first attempt (ps RSS, word-match "hang", sleep mistaken for stall, analysing before checkpointing).
---
# WindowServer monitoring — the lesson

Written 2026-12-09 after watching WindowServer on macOS 15.8.3 for three days (log:
`analysis/windowserver-15.8.3-watch.md`). For two days the monitor reported
"healthy, no build-up" while WindowServer was really at 5.4 GB and the Mac was 17.9 of 18 GB
into swap. The first stall then arrived with no useful data about its lead-up.
Related: [`windowserver-watchdog-logout`](../concepts/windowserver-watchdog-logout.md) (the HID Stall), `bin/session-checkpoint`.

## The mistakes

| # | What I did | Why it was wrong | Do this instead |
|---|---|---|---|
| 1 | Tracked `ps -o rss` (50–190 MB) as "WindowServer memory" | RSS counts only the pages resident in RAM right now. Under memory pressure WindowServer's pages go to the compressor and swap, so RSS *falls* exactly when things get worse. I called those drops "memory released" and "idle test passed". | Track **top `MEM`** (the real footprint, compressed + swapped included). Here it was 5.4 GB, not 150 MB. |
| 2 | Never looked at system swap or memory pressure | A stall is a whole-system memory problem. WindowServer waiting on swap is the beachball. | Record `vm.swapusage`, `kern.memorystatus_vm_pressure_level` and WindowServer's **pageins**. |
| 3 | Grepped the log for `"hang"` | It matched `observedProcessStatesDidChange` ("...C**hang**e"), which is pure noise. | Use `" hang"` / `"watchdog timeout"`, and above all the **files** in `/Library/Logs/DiagnosticReports/` (`*.spin`, `*.shutdownStall`). |
| 4 | Checked every 1–2 hours | A stall builds up over minutes, and a 2-hour snapshot shows nothing about its lead-up. | Sample **every 5 minutes** into a file that survives a restart. The 2-hourly report is only the summary. |
| 5 | Read a 15-minute log gap as "the stall" | It was **system sleep** (`pmset -g log`: 20:39 sleep → 20:55 DarkWake → 20:58 FullWake). | Check `pmset -g log` before calling a log gap a freeze. The 5-minute sampler's rows also go missing during sleep. |
| 6 | When Esa said "the stall happened", started investigating | Esa needed the 17 live chats saved **first** so the Mac could be restarted. Forensics can wait, because the data is on disk. | **Stall = `bin/session-checkpoint stalled` FIRST**, then report, then analyse. |
| 8 | Monitored only **build-up** (memory/ports) | The Dec 8 stall left no mark in any ws-snapshot column, which all stayed flat until it was over. A stall is WindowServer **not answering**, not WindowServer being big. | Measure responsiveness: **`bin/ws-ping`** (1/s window-list round-trip → `~/Library/Logs/ws-ping.tsv`, SLOW rows >250 ms, per-minute max_gap_ms). `ws-snapshot` is context only. |
| 9 | Two sessions worked the same monitor in parallel | Doubled work and two write-ups of one finding | One owner per monitor. Before starting, `git log -- analysis/windowserver-15.8.3-watch.md` and read the newest section. |
| 7 | Assumed WindowServer grows with uptime ("restart buys days") | After a restart and restore it went 2.07 → 5.0 GB in about 2 h and then held flat for 10 h. Its size follows **what's open on screen** (windows, surfaces, displays), not uptime. | Read growth against window/app count. The leak signal is growth while idle and port counts that never come back down. |

## What to monitor (the right thing)

**Primary — the stall itself: `bin/ws-ping`** (responsiveness). **Secondary — the pressure around it: `bin/ws-snapshot`**, below.

### `bin/ws-snapshot` columns

One TSV row every 5 min → `~/Library/Logs/ws-snapshot.tsv` (no root, ~1.6 s per sample).

| Column | Source | Leak / stall signal |
|---|---|---|
| `ws_mem_mb` | `top -pid <WS> -stats mem` | **The** footprint. A rise while idle = leak. |
| `ws_cmprs_mb` | top `cmprs` | Rising = WindowServer being squeezed into the compressor |
| `ws_ports` | top `ports` | Mach ports. Normal: up when apps open windows, down on quit (tested: +212 on TextEdit launch, back on quit). A leak only climbs. |
| `ws_threads` | top `th` | A pile-up = blocked work |
| `ws_pageins` | top `pageins` | Fast growth = WindowServer reading itself back from swap → beachballs |
| `ws_cpu`, `ws_cputime_s` | `ps %cpu,time` | Stuck busy while idle (top's first sample always reads 0, so use ps) |
| `gpu_inuse_mb`, `gpu_alloc_mb`, `gpu_dev_util`, `gpu_rend_util` | `ioreg -c IOAccelerator` PerformanceStatistics | GPU memory and saturation. In the Dec 8 lead-up, device utilisation went 52 → 84 % |
| `swap_used_mb`, `swap_total_mb` | `sysctl vm.swapusage` | System pressure behind everything. macOS adds 1 GB swap files on demand, so "full" means heavy paging, not a hard limit. |
| `mem_free_pct`, `pressure_level` | `memory_pressure -Q`, `kern.memorystatus_vm_pressure_level` (1 normal / 2 warn / 4 critical) | System-wide |
| `load1`, `idle_s`, `displays` | `vm.loadavg`, IOHIDSystem `HIDIdleTime`, `system_profiler SPDisplaysDataType` | Context: busy vs idle, display reconfiguration |
| `new_ws_reports` | find in DiagnosticReports | **Unreliable** (compares against the log file's own mtime). Look at the directory directly instead. |

Also worth a look when there's an incident: the top memory users (`top -l1 -o mem -n 8`). On Dec 8, Sublime Text
(5.7–6.0 GB, and again at once after restore), Safari + WebKit (~5.6 GB) and Terminal (1–1.7 GB) were together the reason 18 GB of RAM was not enough.

## How to set it up (every time)

1. Start both: `bin/ws-ping` and `bin/ws-snapshot --loop 300` (background). It stops at logout/restart,
   so **restart it after every boot**. It is session-run on purpose (no launchd, no nohup).
2. Every 2 h: read the newest row (`tail -1 ~/Library/Logs/ws-snapshot.tsv`) plus `ls -t /Library/Logs/DiagnosticReports | head`, compare with the previous rows, and give one verdict line: better / same / worse / new stall.
3. Do **not** append a line per check to the watch log, because the TSVs are the record. Write to the watch log only when something changes (a stall, a correction, a new tool).
4. Judge **trends across rows**, never one reading. Healthy = ws_mem/ports go up with use and come back down. Leak = ws_mem or ports rising across idle rows. Imminent = pageins accelerating + pressure_level 2→4 + load spike + GPU util saturating.

## When a stall happens

1. `bin/session-checkpoint stalled` — save every session. **Nothing else first.**
2. Restart if Esa asks (`osascript -e 'tell application "System Events" to restart'`). Afterwards: "restore".
3. Then the forensics, from disk:
   - `ls -lt /Library/Logs/DiagnosticReports` — a `WindowServer_*.spin` / `userspace_watchdog_timeout` report means a real WindowServer hang, while a `shutdown_stall_*` around the reboot time is just the restart.
   - `pmset -g log | grep -F -e Sleep -e Wake` — rule out sleep.
   - `ws-snapshot.tsv` rows before the stall time: which column moved first.
   - `ps -o etime -p $(pgrep -x WindowServer)` — same process since boot = it froze and recovered; new process = it was killed (logout).

## Dec 8 incident, for reference

The stall was at about 22:15–22:25, roughly 58 h after boot. Before it: WindowServer at 5.6–5.7 GB, ports about 11.2 k, swap 20–21 GB, load 11–22,
with syncthing, 2× CGPDFService (~58 % each) and kernel_task (49 %) busy. At 22:24 WindowServer dropped to 2.0 GB and ports to 9.8 k
Esa then restarted at 22:29. Open question: at 22:27, `ps` showed WindowServer still PID 176 with 2 days of etime (so it was not restarted), while the 12:15 correction in the watch log reads the 2.0 GB as "already restarted". The PID check is the stronger evidence, but it should be confirmed against the 22:2x log.

- **Session-bound (2026-12-11):** the cron and both samplers die when the Claude session exits (it did ~23:08 on Dec 10; nothing ran overnight until 07:25). After any session restart, say "rearm": restart ws-ping + ws-snapshot --loop 300 and recreate the 2-hourly cron.

## Mistake 10 — ws-ping caught the stalls, nobody looked (2026-12-11)

ws-ping recorded 14.0 s / 15.0 s / 14.4 s stalls at 09:15, 09:16 and 09:58. The 08:53 two-hourly
check came before them, so Esa hit stalls on app switching and nothing reacted. Detection was fine;
**reaction** was missing. Also: during the 09:15 stall WindowServer wrote no log lines at all
(main thread blocked), and loginwindow showed an osascript launch every ~20 s.

Fix (superseded same day by `bin/ws-watch`, ONE process doing ping + snapshot + guard + notification): ws-stall-guard tailed ws-ping.tsv; on any SLOW ≥ 2 s it runs
`session-checkpoint stalled` (≤ once / 10 min), appends top/swap/pressure to
`~/Library/Logs/ws-stall-captures.log`, and prints a STALL line to `ws-stall-guard.out`, which a
Claude Monitor turned into an alert. **Rearm now = start `bin/ws-watch` only.** No cron, no Monitor.

## The "stall" → restart → "restore" contract (as run 2026-12-11 10:15)

- **"stall"** → `bin/session-checkpoint stalled`. All running → records every Claude/Codex/Gemini/etc.
  session in Terminal.app, iTerm2 and tmux (session id, name, folder, app) to
  `~/.claude/checkpoints/latest.json` (10:15: 25 saved — 22 Terminal, 1 iTerm2, 2 tmux).
  Report the count + list. Then Esa restarts.
- Saves *which conversation in which folder in which app*, not scrollback, window positions or
  plain shell tabs. Every conversation's full history is already on disk; resuming reloads it.
- **"restore"** after boot → `restore --dry-run`, restore ONE session, screenshot it, then the rest
  (`claude --resume <id>` in its folder, same app), then `--dry-run` must say "0 to restore".
- ws-watch is session-bound: after restore, start `bin/ws-watch` again.

## Restore cascaded every window (2026-12-11 evening)

Two faults, both silent:
1. **Auto-saves dropped the positions.** The Stop hook saves after every Claude reply; from 14:40 on
   its Terminal query came back empty (cause still unknown: errors went to /dev/null). Snapshots
   at 14:40 and 15:43 had 1 position of 24 (iTerm2 only) and replaced the 13:14 one (23 of 23).
   Restore used 15:43. Fix: a save that can't read positions now **carries each session's last
   known position forward**, and failures go to `~/.claude/checkpoints/save-errors.log`.
   The hook tries once (8 s); "stall" retries 10/30/60 s.
2. **Restore never moved a window.** `set bounds of (first window whose tabs contains t)` moved
   nothing. Now: `set bounds of front window` right after `do script`, done twice (0.3 s, then
   0.5 s) because Terminal may re-cascade a new window. Colour errors are wrapped so they can't skip it.
Not yet proven on a real restore. Next "restore": reopen ONE, screenshot, check its position against the snapshot.
If `save-errors.log` fills up, the hook context can't script Terminal: look there first.
