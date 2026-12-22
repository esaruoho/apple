---
description: After a restart / HID Stall — reopen every AI CLI session (Claude, Antigravity/agy, Codex, Gemini, etc.) that was running before the reboot/crash (Terminal or iTerm), via session-checkpoint. Usage `/restore`.
allowed-tools: Bash
---

Run `bin/session-checkpoint restore --dry-run` (or `/Users/esaruoho/work/apple/bin/session-checkpoint restore --dry-run`), show the list, then run `bin/session-checkpoint restore` and confirm "0 to restore" with another `--dry-run`.
