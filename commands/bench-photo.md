---
description: Take a photo on the USB-tethered iPhone (Wi-Fi/Bluetooth stay off) and pull it into the Mac automatically, then look at it and file it. Full loop: ~/.claude/skills/bench-photo/SKILL.md
allowed-tools: Bash, Read
argument-hint: [outdir] [timeout-seconds]
---

Follow `~/.claude/skills/bench-photo/SKILL.md`.
1. Start in the background: `/Users/esaruoho/work/merlib-dump/experiments/bb3d/usb-photo.sh ${1:-$HOME/Pictures/iPhone-Latest} ${2:-300}`
2. Tell Esa "Ready, take it now."
3. When it completes, Read the JPEG and say what it shows.
