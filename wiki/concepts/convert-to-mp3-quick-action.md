---
description: Right-click any audio file in Finder → 320 kbps MP3 beside it. How the "Convert to 320k MP3" Quick Action works, why it failed on FLAC, how to build your own and test it from the terminal.
---

# Convert to 320k MP3: a Finder Quick Action

Right-click an audio file in Finder, choose **Quick Actions ▸ Convert to 320k MP3**, and `song.mp3` appears beside
`song.flac`. The same converter runs in the terminal as `mp3 song.flac`.

## How it fits together

| Part | Where | Job |
|---|---|---|
| Quick Action | `~/Library/Services/Convert to 320k MP3.workflow` | Puts the item in Finder's menu and passes on the selected files |
| Converter | [`bin/mp3`](../../bin/mp3) | Does all the work |
| Slash command | `/mp3` | The same converter from Claude Code |

The Quick Action holds one line, so a fix to `bin/mp3` reaches Finder and the terminal together:

```bash
"$HOME/work/apple/bin/mp3" -- "$@"
```

## Why it failed on FLAC

The Quick Action used to run `lame -b 320 "$f"`. LAME is an MP3 *encoder*: it reads WAV and AIFF, but not FLAC. Finder
still offered the action, because a FLAC counts as audio (`public.audio`), and then LAME stopped with:

```
Warning: unsupported audio format
Can't init infile '….flac'
```

`ffmpeg` decodes the file and hands the audio to LAME's own encoder library (`libmp3lame`) in one step. It needs no
temporary WAV, and no separate path for each format:

```bash
ffmpeg -i song.flac -map 0:a:0 -c:a libmp3lame -b:a 320k song.mp3
```

`flac -d` followed by `lame` also makes an MP3, but the tags and cover art are lost at the WAV step. `ffmpeg` comes
from Homebrew (`brew install ffmpeg`), because macOS ships no MP3 encoder.

## What `bin/mp3` adds to that one line

- **Tags and cover art carry over.** Ogg and Opus keep their tags on the audio stream, so those are read from there.
- **Video works too.** Only the sound is used; a real video track is never mistaken for cover art.
- **An existing MP3 is left alone.** `mp3 -f song.flac` replaces it.
- **No half-written files.** It writes to a temporary file and renames it when finished.
- **One bad file doesn't stop the rest.** The others convert, and the bad one is reported.

320 kbps is the highest MP3 bitrate. It cannot restore quality that a lossy source has already lost.

## Build your own

1. Open Automator and create a new **Quick Action**.
2. Set *Workflow receives current* to **audio files** in **Finder**.
3. Add **Run Shell Script** and set *Pass input* to **as arguments**. With the default, *to stdin*, `"$@"` is empty.
4. Paste your command. Keep the quotes around `"$@"`, or filenames with spaces break.
5. Save. It is stored in `~/Library/Services/`.

Two things to know:

- **Your shell profile isn't loaded.** Homebrew tools aren't found by name, so use full paths or set `PATH` inside the
  script, as `bin/mp3` does.
- **Errors become a dialog.** If the script exits with an error, Finder shows what it wrote to stderr. Make that
  message readable.

## Test it without clicking

```bash
automator -i "/path/to/song.flac" ~/Library/Services/"Convert to 320k MP3.workflow"
```

This runs the real workflow and prints the same error text the dialog would show.

## If something goes wrong

| You see | Meaning |
|---|---|
| `already exists, left alone` | The MP3 is already there. Delete it, or use `mp3 -f` in the terminal |
| `unsupported audio format` | An old copy of the action that still calls `lame` is running |
| `ffmpeg not found` | `brew install ffmpeg` |
| `mp3` does something odd in the terminal | An alias is hiding the command. Check with `type mp3`, clear with `unalias mp3` |

The alias was a real bug here. `alias 320="lame -v -b 320 '$1'"` fills in `$1` when the profile loads, when it is
empty, so LAME was handed an empty filename. Aliases take no arguments: use a function or a script.

## Tested

2026-12-24, through `automator` and the terminal: FLAC (including 96 kHz with cover art), WAV, Opus and MP4 video.
Clicking the item in Finder's menu was not part of that test. Report card: [`features/mp3.feature`](../../features/mp3.feature).

Related: [finder-tag-pipeline](finder-tag-pipeline.md), [automator-vs-shortcuts](automator-vs-shortcuts.md),
[finder-toolbar-locked](finder-toolbar-locked.md).
