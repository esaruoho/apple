# homepod-switches: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/9c51a418-152c-4b9d-91a6-b38a7e822966.jsonl
- Session ID: `9c51a418-152c-4b9d-91a6-b38a7e822966`
- Resume: `claude --resume 9c51a418-152c-4b9d-91a6-b38a7e822966`
- Built 2027-01-02, 12:00 to 12:02 EET.
- Card: [homepod-switches.feature](homepod-switches.feature)

## What was asked
Esa, at home with a laptop and a HomePod mini: "i want to be able to run shortcuts on the homepodmini", without the iPhone
having to be on Wi-Fi. Then: "we need to document this as something that HomePodOS should have ... build room report."
And no sound while building, because the family was reading and playing.

## What was decided
- The laptop poses as a HomeKit switch. Siri passes only on or off, so this is for fixed commands, not questions.
- Quiet by default, and `test` never makes a sound. All testing was silent.
- HAP-python and pyatv, in their own folder (~/.local/share/homepod-switches/venv), because macOS offers no public way
  to pose as an accessory or to send a file to a HomePod from a script.
- `serve` runs in a visible window. No background service.

## RESULT
- Files: bin/homepod-switches, bin/room-report, bin/test-homepod-switches, painpoints/HOMEPOD-001, wiki/devices/HomePod.md.
- Still to do with sound allowed: add the switch in the Home app, then hear it on the HomePod.
- direct-push, no PR. Commits: `git log -- features/homepod-switches.feature`.
