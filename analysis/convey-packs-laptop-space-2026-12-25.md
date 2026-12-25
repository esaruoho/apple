# convey-packs on the laptop: 113 GB, what it is, how to free it safely (2026-12-25)

## What is there
- 111 GB is .mp4 video. Audio (m4a/wav) is ~1 GB; the rest is text (transcripts, indexes).
- 87 GB = `*/clips/` — the short cut-up answer clips (4-9 s each), hundreds of thousands of them.
- 21 GB = full films in `*/downloads/` and `*/corpus/`.
- Biggest packs: john-bedini 26 GB, steve-jobs 7.3, mike-clarke 5.3, eftv-02 5.2, stanley-meyer 3.9, howard-johnson 3.7, then the eftv episodes.

## Is the Mini safe?
- Syncthing folder `convey-packs`, type send-receive, shared RayMac ↔ CloudcityMacMini, ignoreDelete false.
  => a plain delete on the laptop WOULD delete it on the Mini. Never `rm` there directly.
- Syncthing reports the Mini needs 0 bytes: every file the laptop has, the Mini has too.
- The whole folder is 785 GB; the laptop already holds only 114 GB of it (older .stignore rules).
- 3 old folder deletions (eric-dollard, eftv-01/02 *-1080p, from Oct/Nov) are pending on the Mini and not applied, because the Mini still has a `downloads` subfolder in them. Harmless; left alone.

## Safe way to free ~108 GB
1. Add to the laptop's `.stignore` (it is local-only, never synced): every pack's video —
   `*/clips/*.mp4`, `*/downloads/*.{mp4,webm,mkv,mov}`, `*/corpus/**/*.mp4`.
2. Let Syncthing rescan, so those files become "ignored" on the laptop.
3. Delete them on the laptop. Syncthing does not send deletions of ignored files, so the Mini keeps everything.
4. Verify: Mini completion still shows needBytes 0 and its global size is unchanged.

## What changes after
- Spitting Image REAL answers stream from the Mini (film-serve), else YouTube (done today).
- Anything that still reads local clips directly (Mirror's clip-queue fallback, freezeflow if run on the laptop) would need the Mini.
- Text stays local, so search/answer lookup is still instant.

## Correction + detail (later the same day)
- The 87 GB of clips = 38 GB in the 50 eftv-* episode packs (3,934 longer clips, ~10 MB each) + ~49 GB in the person packs (john-bedini 10.7, steve-jobs 7.7, mike-clarke 5.6, stanley-meyer 4.1, howard-johnson 3.9, andre-assis 2.8, mtech-ringer 2.0, don-smith 1.5, tom-bearden 1.4, david-chester 1.3, gerard-morin 1.1, smaller ones under 1 GB).
- They are NOT here because of Spitting Image. The Mini's clip pipeline (convey video → speaker split → oracle clip packs) makes them for oracle/Mirror/freezeflow; Syncthing copies everything not in .stignore to the laptop. Spitting Image only reads them.
- Full films on the laptop: 46 files, ~21 GB, almost all John Bedini Energy-from-the-Vacuum episodes (list in the chat reply), plus Tom Talks Tesla (0.28 GB) and a Moray King Clash cut.
