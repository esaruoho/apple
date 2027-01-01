---
description: "Music" is huge in iPhone Storage but hardly any songs are downloaded - it is album covers. Why Apple keeps them, and how `bin/iphone-covers` deletes them over the cable.
---

# The iPhone's hoard of album covers

**Symptom:** iPhone Storage says Music uses many GB, but the songs on the phone add up to almost nothing.

**Fix:** turn off Sync Library, then delete the covers from the Mac.

```bash
iphone-covers                       # how many, how big, how many belong to nothing (read-only)
iphone-covers delete                # dry run
iphone-covers delete --yes          # one cover as a test, then the rest
iphone-covers delete --yes --wait   # the same, once the phone is plugged in
```

1. On the phone: **Settings ▸ Apps ▸ Music ▸ Sync Library off.** The library stays in Apple Music. If it stays on,
   the covers will probably come back.
2. Cable in, phone unlocked, Trust tapped. Run `iphone-covers delete --yes`.
3. Don't copy the covers to the Mac first. They come from Apple Music, and the phone can fetch them again.

## Measured on one iPhone 16 Pro (iOS 27.2.1, 31 Dec 2026 and 1 Jan 2027)

| | Before | Sync Library off | Covers deleted |
|---|---|---|---|
| "Music" in iPhone Storage | 15.45 GB | the owner saw no change | not checked |
| Songs actually downloaded | about 10 MB | | |
| Songs in the phone's list | 88,031 | 3,776 | 3,776 |
| Albums in the phone's list | 23,647 | 1,955 | 1,955 |
| Cover files | 57,904 (14.6 GB) | 57,904 | 0 |
| Free on the phone | under 1 GB | 0.8 GB | 15.6 GB |

Deleting took 24 seconds. iOS refused nothing.

## How can there be so many?

With Sync Library on, the phone lists the **whole** Apple Music library, including every song that isn't downloaded.
It also saves pictures to go with that list. Three things add up:

1. **Artists get pictures too, not only albums.** 17,560 of the files were artist pictures.
2. **They are big.** The folder is called `Originals`. The middle file was about 208 KB and the largest 7.3 MB.
   58,000 files at an average of 253 KB is 14.6 GB.
3. **iOS didn't clear out the old ones.** This is the real fault:
   - *Before* anything was switched off, 20,308 covers (35%) already belonged to nothing in the library.
   - After Sync Library went off, 56,006 of 57,896 belonged to nothing, and every file was still there.
   - The phone was down to a few MB free, and they still stayed.

**Not known:** why Apple doesn't clear them. Apple's support pages and the web turned up nothing about this folder. A
cleanup that never runs, or one that doesn't count these files as clearable, would both look like this. Everything here
comes from one phone with a very large library.

## Where it all is

Paths are inside the phone's media folder, which is reachable over the cable (AFC):

| Path | What |
|---|---|
| `/iTunes_Control/iTunes/Artwork/Originals/<2 hex>/<rest>` | the cover files, JPEGs in the ones checked |
| `/iTunes_Control/iTunes/MediaLibrary.sqlitedb` | the phone's music list (about 0.5 GB here) |
| `/Music/Downloads`, `/Music/Cache` | downloaded songs, and the streaming cache |

In the music list, `artwork` has one row per file and `artwork_token` says who uses it. A cover whose token isn't in
`artwork_token` belongs to nothing. `entity_type`: 0 song, 1 playlist, 2 artist, 4 album, 7 album artist.

The tool deletes files only and never writes to the music list, so its `artwork` rows stay behind. Some albums may show
a blank cover for a while.

## Traps

- **"Music" in iPhone Storage does not mean songs.** Measure before telling anyone to remove downloads.
- **Turning off Sync Library is not enough.** Guides online suggest it; here it cut the list and left every cover.
- **A nearly full phone should not be restarted** until some space is free. It may not start up again.
- **`afcclient ls` can't show sizes,** so the tool talks to `libimobiledevice` directly (Homebrew; Apple has no tool
  that reaches this folder).

Related: [Commanding iPhone apps from the Mac](iphone-app-launch-devicectl.md),
[iPhone over USB](iphone-usb-capture-probe.md), [Messages attachment store](messages-attachment-store.md).
