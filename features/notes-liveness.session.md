# Session: notes-liveness (2026-12-09)

## How to get back
- Transcript: `/Users/esaruoho/.claude/projects/-Users-esaruoho-work-convey/d8e31281-59e3-4a1a-b075-c981895afeb7.jsonl`
- Session ID: `d8e31281-59e3-4a1a-b075-c981895afeb7`
- Resume: `claude --resume d8e31281-59e3-4a1a-b075-c981895afeb7`
- Time: 2026-12-09 17:48–18:05 EET

## What happened
- 17:48 Esa wrote "What does a wimshurst device do? #pcc" on the iPhone; no answer.
- The note was not on the Mini at all; restarting Notes synced it in ~40 s.
- PCC answered in 8 s; the append Shortcut timed out (45 s), status delivery_uncertain, note empty.
- Retrying the Shortcut hung again even after killing the Shortcuts helpers.
- Root cause: Mini screen locked (CGSSessionScreenIsLocked=Yes).
- Delivered the answer by hand as "Re: What does a wimshurst device do?" (notes-new).
- Esa: "we need to make sure the Notes sync doesnt die, and the Shortcuts feature doesnt die.
  This needs to always answer in real time."
- Built: Re: fallback (8a74ed49), lock-aware delivery + notes-liveness watchdog (c9115ee3),
  Boot tab compiled into Cloudcity-Boot (backup: ~/work/main.scpt.bak-20261209 on the Mini).
