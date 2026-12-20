---
description: Spitting Image.app — talk to the archive's people (Bearden, Bedini, Grotz, Mallove, Dale Pond, ~77 in all) and get answers back as a talking face; REAL filmed clips + SYNTH grounded answers.
---

# Spitting Image (app)

> "I would like to ask Aristotle a question, and get an answer back." — Steve Jobs

A native SwiftUI app where you pick a person from the free-energy archive, ask a question
(typed or spoken), and they answer: in their **own filmed words** when the archive has
interview footage of them, and/or as a **written answer from their own archived words**,
spoken by a voice while their portrait's mouth moves. Built 2026-12-20.

- App: `~/work/apple/spitting-image/SpittingImage.app` (also `/Applications/SpittingImage.app`)
- Build: `~/work/apple/spitting-image/build.sh [--install]`
- Backend: `convey spit people|ask|real|face|voice|say` → `~/work/convey/convey/spitting.py`
- Card: `~/work/convey/spitting-image.feature` · design: `~/work/convey/docs/spitting-image-app-design-2026-12-20.md`

## Answers come in two honest kinds
| Label | What it is | Where it comes from |
|---|---|---|
| **REAL** (green) | Their own voice and face, cut from filmed interviews | `convey oracle` over `~/work/convey-packs/<slug>/corpus.index.json` (21 people, e.g. Bedini 11,549 clips) |
| **SYNTH** (orange) | Written in their voice from their own words, then spoken | quote ledger ✅ own-words rows + speaker-isolated transcripts → Claude (MLX fallback) |

SYNTH answers list their **Sources**. Any phrase in quotation marks is checked word for word
against those sources, and loses its quote marks if it is not there.

## Who you can talk to
The people come from what the archive already has, merged by surname:
1. `convey/kb/roster/sages.yaml` seats with a quote ledger.
2. `merlib-dump/sources/*/Person.md` people (made by `convey transcript` intake).
3. `convey/kb/roster/spitting-image.yaml` extras: add a person there with their `folders:`.

## Faces
- Each person has a pair of images per style (`real`, `caricature`, `pixel`): mouth closed and mouth open.
  Only the mouth region differs, so crossfading them by audio level reads as talking.
- Drawn by Gemini through the same key and API as `convey 8bit`. Likeness comes from frames of
  the person's own clips. **Drop a photo on the face** to redraw it from that photo (e.g. Toby Grotz).
- Stored in `~/work/convey/kb/spitting-image/faces/<slug>/`.

## Voices
- Instant: a distinct Apple voice per person.
- Cloned: people with a voicebox profile (Tom Bearden) get the answer again in their own cloned
  voice once the Mac Mini renders it (Syncthing queue, minutes).

## Gotchas learned building it
- `say -o x.aiff --data-format=LEI16@…` writes a **0-byte file**. Little-endian data needs `.wav`.
- voicebox splits long text into `-p00…` parts. A glob on `<id>*.wav` finds a *part*, not the answer.
  Join all parts before playing, and never call `voicebox-submit --join` from an app, because it opens a player.
- Screenshot the app by **window id** (`screencapture -l <id>`), never by screen rectangle.
  A rectangle captures whatever window is on top.

Related: [[convey]], [[fm_worker_fleet_llm]], `wiki/concepts/macos-app-icon-sizing.md`, `shared/SupportHelp.swift`.
