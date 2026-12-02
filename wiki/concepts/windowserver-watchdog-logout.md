---
description: Long-uptime Cmd-Tab cursor freezes and black-screen logouts are one WindowServer failure (HID queue behind a stalled main thread, killed by watchdogd at 40 s). Evidence, Apple's public record, mitigations, claude-checkpoint recovery.
---
# The HID Stall — WindowServer watchdog logout (cursor freeze → black screen → login window)

**Name:** call it **"the HID Stall"** (from the `com.apple.WindowServer.HIDEvents` queue that the watchdog names). Early warning: **HID wobble** (10 s Cmd-Tab freeze). Fatal: **HID Stall** (40 s → kill). Recovery: `claude-checkpoint restore`. Feedback draft: ~/Desktop/WindowServer-Feedback-2026-12-02/.

Esa has experienced this pattern **since about 2009**, across Mac hardware and macOS releases
(Esa's own account). On RayMac (Mac15,6, 18 GB, macOS 15.6.1) it is documented with system reports:

## One failure, three symptoms
1. **10 s cursor freeze after Cmd-Tab.** WindowServer's main thread stalls, often while it
   reads window images back from swap. The mouse event queue
   (`com.apple.WindowServer.HIDEvents`) waits behind it, and the pointer stops moving.
2. **Black screen → login window.** The stall reaches 40 s, so `watchdogd` kills WindowServer.
   loginwindow ends the session (`WindowServerExited`), and every app in it dies, including all
   Claude sessions.
3. **Mouse much faster afterwards.** The input devices are recreated, and Karabiner's virtual
   HID device reconnects. The user's tracking speed (`com.apple.mouse.scaling` = 0.875) is not
   re-applied correctly. Fix: open System Settings ▸ Mouse and nudge the slider. Quitting and
   reopening Karabiner-Elements also works.

## Evidence (in /Library/Logs/DiagnosticReports)
- `WindowServer_2026-11-27-124524_RayMac.userspace_watchdog_timeout.spin`: "unresponsive dispatch
  queue(s): com.apple.WindowServer.HIDEvents … WindowServer main thread 40 seconds". WindowServer had
  been running for 12.7 days.
- 2× `WindowServer_*.cpu_resource.diag` the same day.
- `JetsamEvent-2026-12-01-143158.ips`: memory full. sublime_text 5.5 GB, **WindowServer 4.5 GB**,
  Safari 2 GB, 14 claude sessions at ~420 MB each.
- 2026-12-01/02: swap at 4.6 → 5.6 GB used and still growing, free RAM about 60 MB, WindowServer at
  30–48% CPU.

## Does Apple know?
No public Apple acknowledgement or fix note has been found. The pattern ("userspace watchdog
timeout … no successful checkins from WindowServer") has been reported in Apple Community threads
from Catalina (2019) to macOS 26. A 2025–26 developer-forum thread on 40/80 s WindowServer
check-in hangs has no answer. One public report (an openai/codex GitHub issue) ties the kill to
`VMCOMPRESSOR_SPACE_SHORTAGE`, which matches the memory-pressure trigger here. To file a report:
**Feedback Assistant**, with the `.spin` and `JetsamEvent` files attached.

## Mitigation (ours)
- Keep memory below the line: Sublime Text (5.5 GB), Safari tabs, idle Claude sessions.
- When the 10 s freezes begin, log out and back in yourself. It does the same thing as the
  watchdog kill, but at a moment you choose.
- **`bin/claude-checkpoint`** saves every live session (pid → sessionId → cwd) to
  `~/.claude/checkpoints/latest.json`. After a crash, `claude-checkpoint restore` reopens each
  one in an iTerm2 tab (`claude --resume <id>`), 1.5 s apart.
