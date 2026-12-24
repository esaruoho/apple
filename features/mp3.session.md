# Session — mp3: any audio to 320 kbps MP3

## How to get back
- Transcript: [a1f4b7dd-7d3b-47a4-9575-cb345896f43c.jsonl](file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/a1f4b7dd-7d3b-47a4-9575-cb345896f43c.jsonl)
- Resume: `cd ~/work/apple && claude --resume a1f4b7dd-7d3b-47a4-9575-cb345896f43c`
- Real date: 2026-12-24, about 20:30 EET.

## The request
Esa: the "convert to 320kbps mp3" Quick Action errors on a FLAC ("unsupported
audio format"). Fix it, and make `mp3 filename` produce a high-quality mp3 with
the same name.

## What was wrong
- Both Quick Actions ran `lame -b 320`. LAME cannot read FLAC.
- `mp3` was an alias to `320`, which was `lame -v -b 320 ''`. The `$1` expanded to
  nothing when the profile loaded, so LAME got an empty input filename.

## Decisions
- One script, `bin/mp3`, called by the terminal and both Quick Actions.
- ffmpeg, because macOS ships no MP3 encoder.
- No overwriting without `-f`; output goes through a temp file.
- The old alias was removed from `~/.bash_profile`, since an alias hides a command.
- Backups: `~/.config/apple-backups/mp3-2026-12-24/`.

## Verification
- The FLAC that failed was converted by the real Quick Action through `automator`:
  320 kbps, 173.59 s in and out, tags and cover present, FLAC checksum unchanged.
- "MP3_2" was run the same way on a test FLAC.
- Also tested: opus, mp4, 96 kHz 24-bit, odd filenames, corrupt input, existing output.
- Not tested: clicking the menu item in Finder by hand.
