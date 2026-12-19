# Spitting Heads: scratch a film, hold Space, keep the teachable moment

Date: 2026-12-19. Follows `analysis/talkshow-videosynth-loop-2026-12-19.md`. Code: `mirror/Mirror.swift`, `bin/host`, `host/host-face.swift`, `host/host-export.swift`.

## Esa's aim, in his words

"I should be able to scratch a complete video, and press space down, to extract content from it, and have it become a clip that I can express. It is a video-editing video-synthesizer answerer thing." The content "should be watchable multiple times", and highlighted segments are "the A-quality Reels that can be used for answers, and for principles. This is the teachable moment of a video."

## The loop as built

1. **Ask** by typing on the glass (Enter) or speaking. A Space tap also asks.
2. **A talking head answers.** Clips with the guest on camera rank first (Vision face check, cached).
3. **It holds still.** A clip that is playing is never replaced unless you ask again. Mic audio during playback is the clip's sound, shown as "heard", and never asks anything.
4. **Sentence by sentence.** Playback starts at a whole sentence. The caption shows only the sentence being spoken, with the word lit (estimated timing).
5. **Scratch** with a two-finger sideways swipe. Playback resumes when you stop.
6. **Whole film** with ⌥W: every part of the film in order, playing straight through.
7. **Extract** by holding Space while it plays. The held words turn red, and letting go saves them as a Reel. ⌥S keeps the current sentence, and ⌥I/⌥O mark from–to.
8. **Reels are kept**: each is its own `.mp4` in `~/Movies/Host/Reels/`, logged in `~/Library/Application Support/Host/reels.jsonl`. A later question that shares words with a Reel gets the Reel first.

## Limits, stated plainly

- Word timing is estimated from character share; the packs have no word timestamps. A Reel can start or end a word early or late.
- A Reel stays inside one clip. Holding Space across a clip boundary keeps only the part in the clip where you let go.
- Only `tom-talks-tesla` exists as a full film on disk; other films are their cut clips in order.
- Reel matching is word overlap, not meaning.

## Next steps worth doing

- Word timestamps per clip (on-device `SFSpeechRecognizer` on the clip audio gives word times), so karaoke and Reels cut exactly on words.
- Reels across clip boundaries in whole-film mode.
- A label for a Reel (the principle it teaches), typed after saving.
