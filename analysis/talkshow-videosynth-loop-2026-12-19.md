# Talk show: Esa hosts, the videosynthesizer answers

Date: 2026-12-19. Follows `analysis/videosynthesizer-design-2026-12-19.md` and Mirror.app (`mirror/`).

## The loop, in Esa's words

"The host is me. I'm talking. It gets transcribed. The mirror displays things, too. We have a vault with video. I talk to a videosynthesizer. It comprises video and audio clips. It responds."

## The loop as pieces

| Step | Piece | Status |
|---|---|---|
| 1. Esa speaks | live mic | new: streaming on-device `SFSpeechRecognizer` (extends `bin/speech-transcribe.swift`, which only does files) |
| 2. Speech becomes text | same tool, one utterance per pause | new |
| 3. The mirror adds what is on screen | Mirror selections → `~/Library/Application Support/Mirror/clips.md` | built |
| 4. Text finds clips | freezeflow `/api/ask?q=<Person>, <question>` → ranked clips from disk | built (freezeflow session) |
| 5. The answer plays | freezeflow player / `bin/splitview` left pane | built |
| 6. The show is recorded | every utterance + chosen clip appended as ledger ops | new, small |

Zero tokens on the whole loop: on-device speech, local clip ranking, local playback. A model is asked only when Esa asks for analysis.

## Proposed first milestone

`bin/host`: listens to the mic, writes each utterance to a transcript, sends it to `/api/ask` with the current guest, and plays the top clip. The guest is set by saying their name ("Bearden, what is a scalar wave?"), which freezeflow's `split_question` already parses. Mirror selections become context that the next utterance can refer to ("what about this").

## Open questions

1. Is the guest always named in the sentence, or is one person on stage at a time?
2. Should the answer cut in as soon as Esa pauses, or wait for a keyword / button?
3. Does the mirror selection replace the question, or add context to it?
