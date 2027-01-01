---
description: Long-uptime Cmd-Tab cursor freezes and black-screen logouts are one WindowServer failure (HID queue behind a stalled main thread, killed by watchdogd at 40 s). Evidence, Apple's public record, mitigations, session-checkpoint recovery.
---
# The HID Stall — WindowServer watchdog logout (cursor freeze → black screen → login window)

**Name:** call it **"the HID Stall"** (from the `com.apple.WindowServer.HIDEvents` queue that the watchdog names). Early warning: **HID wobble** (10 s Cmd-Tab freeze). Fatal: **HID Stall** (40 s → kill). Recovery: `session-checkpoint restore`. Feedback draft: ~/Desktop/WindowServer-Feedback-2026-12-02/.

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
  Sublime's share came from hundreds of windows: fixed 2027-01-01, see [sublime-shelf](sublime-shelf.md).
- When the 10 s freezes begin, log out and back in yourself. It does the same thing as the
  watchdog kill, but at a moment you choose.
- **`bin/session-checkpoint`** saves every live session (pid → sessionId → cwd) to
  `~/.claude/checkpoints/latest.json`, including which app hosts it (`app`: Terminal / iTerm2 /
  tmux) and, for Terminal, each window's bounds, colours, profile and title (`look`). After a
  crash, `session-checkpoint restore` reopens each one **in the app it came from**, puts the window
  back, and launches it with `unset COLORTERM COLORFGBG; export TERM=xterm-256color` (`--in <app>`
  forces one app). 1.5 s apart.

## Stuck-menu incident, 2026-12-10: what went wrong and the rules it left

**Symptom:** Terminal's Shell menu stuck open over everything (even Mission Control); no typing
in any Terminal window. `sample` showed Terminal idle inside `NSMenuTrackingSession`, waiting for
events that never came. The sidepulse status-bar item had started a minute before (suspect).
Escape, Mission Control and killing sidepulse did not release it. Force-quitting Terminal did.

**Mistakes (Claude's), in order:**
1. Restore put every Terminal session into **iTerm2** (it used iTerm2 whenever iTerm2 was
   running) and never recorded where a session ran. Fixed: `app` per session, restore into it.
2. Moving them back: Terminal had been **launched from Claude's own iTerm shell**, and the new
   shells carried `COLORTERM=truecolor`. With the profile's `TERM=ansi`, the TUIs sent 24-bit
   colour Terminal.app can't render: red/teal/grey blocks, typing garbled. Fixed: the launch line
   unsets COLORTERM/COLORFGBG and sets `TERM=xterm-256color`.
3. Blamed WindowServer instead of the change Claude had just made. Rule: **when it breaks right
   after your action, suspect your action first.**
4. Mass-restarted 22 sessions three times without looking at one. Rule: **restore ONE session,
   screenshot it, Read the screenshot, then do the rest.**
5. Window colours and positions from before the crash weren't recorded, so they couldn't come
   back. They are saved now.

**Correct stall procedure:**
1. `bin/session-checkpoint stalled` (snapshot first, always).
2. Diagnose read-only: `ps -o stat,%cpu -p <pid>`, `sample <pid> 2`. Stuck menu = menu tracking loop.
3. Only with Esa's OK: force-quit the stuck app (`kill`, then `kill -9`).
4. `restore --dry-run`, restore **one**, `screencapture` + Read, then the rest.
5. Done when `--dry-run` says 0 to restore AND the screenshot is clean.
6. `restore` ends by running `sestit` (since 2026-12-22): it waits up to 60 s for the sessions to
   start, then names each Terminal tab `folder · session · id`. Skipped if Terminal is not running.
