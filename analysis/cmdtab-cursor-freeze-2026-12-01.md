# Cmd-Tab → ~10 s cursor freeze after long uptime (2026-12-01, uptime 4d7h)

## Measurements
- RAM 18 GB; **wired 8.9 GB**; free pages ~80 MB; swap **4.6 / 5.1 GB used**; 7.3 M pageouts
- WindowServer 47% CPU (4d uptime); WindowManager 14%; AXVisualSupportAgent 17%
- 6+ long-lived `claude` processes (130–300 MB each), mediaanalysisd 38%, mds_stores 32%, CGPDFService burst

## Theory (ranked)
1. **Memory starvation → page-in stall.** Cmd-Tab makes the target app re-render; its pages and its
   WindowServer surfaces were swapped out. WindowServer blocks waiting for the page-in, and the cursor
   is drawn by WindowServer, so the cursor stops too. The swap file is nearly full, so macOS also
   compresses and grows swap at the same moment. Fits "only after long uptime".
2. **WindowServer bloat** — window and surface count grows over days. WindowManager and
   AXVisualSupportAgent make every app switch cost more.
3. Background I/O (mediaanalysisd, Spotlight) makes the page-in slower.

## Fixes, cheapest first
- Quit the stale `claude` sessions and the idle Safari tabs. Check that swap usage drops.
- `killall AXVisualSupportAgent` (relaunches on demand) (Stage Manager is OFF — WindowManager does tiling, desktop widgets, click-to-show-desktop).
- Last resort: log out and back in (restarts WindowServer). This clears the bloat without a reboot.

## After closing 54 Finder windows (21:27)
- WindowServer CPU 47.7% → 29.4%; WindowManager 14% → 0%
- Wired memory 8.9 GB → 8.6 GB (−326 MB)
- Swap used 4.59 → 4.71 GB (swap file grew from 5 to 6 GB); free RAM still ~60 MB
- Verdict: helped window drawing (theory 2); memory shortage (theory 1) not fixed

## Black screen → login = WindowServer watchdog kill (evidence)
- `WindowServer_2026-11-27-124524_RayMac.userspace_watchdog_timeout.spin`: "unresponsive dispatch queue
  com.apple.WindowServer.HIDEvents … WindowServer main thread 40 seconds". WindowServer up ~12.7 days.
  watchdogd kills WindowServer → the whole GUI session dies (all terminals/claude sessions).
- Also 2× WindowServer `cpu_resource.diag` the same day (13:09, 14:18).
- `JetsamEvent-2026-12-01-143158`: memory at its limit. Largest: sublime_text 5.5 GB, **WindowServer 4.5 GB
  in memory**, Safari 2.0 GB, Finder 742 MB, mediaanalysisd 729 MB, claude sessions ~410–480 MB each.
- So: the 10 s cursor freeze and the logout are the same failure. The HID-event queue (the mouse) is
  stuck behind the WindowServer main thread. Under 10 s = a freeze; 40 s = a watchdog kill.
- Strange mouse speed afterwards: after a restart, WindowServer re-creates the HID devices, and
  Karabiner's virtual HID device reconnects. Pointer acceleration/speed can be applied
  wrong or twice until the device reconnects (theory; unplug/replug or restart Karabiner).
