---
description: Turn any audio file (flac, wav, aiff, m4a, ogg...) into a 320 kbps MP3 with the same name, beside the original.
allowed-tools: Bash
argument-hint: [-f] <audio file> [more files...]
---

Run the apple-skill `mp3` converter on `$ARGUMENTS`.

Use Bash to execute (one call, then stop). Quote each file path:

```
"$HOME/work/apple/bin/mp3" $ARGUMENTS
```

- Tags and cover art carry over; the original is untouched.
- An existing `.mp3` is left alone unless `-f` is given.
