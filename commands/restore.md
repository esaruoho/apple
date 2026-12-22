---
description: After a restart / HID Stall — reopen every AI CLI session (Claude, Antigravity/agy, Codex, Gemini, etc.) that was running before the crash (Terminal or iTerm), via session-checkpoint. Usage `/restore`.
allowed-tools: Bash
---

Run `/Users/esaruoho/work/apple/bin/session-checkpoint restore --dry-run`, show the list, then run `/Users/esaruoho/work/apple/bin/session-checkpoint restore` and confirm "0 to restore" with another `--dry-run`. Restore ends by running `sestit` (names the Terminal tabs after their sessions); if it reports sessions not up yet or a failure, run `/Users/esaruoho/work/apple/bin/sestit` once more.
