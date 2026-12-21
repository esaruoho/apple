---
title: "Hue + Mirror: what's undone, what was promised and not done"
date: 2026-12-21
type: confession / open-items
---

# Hue + Mirror: what's undone, what was promised and not done

## Promised, not done
1. **Asking questions about the marked lines ("hue a little bit more").** This was the core of the original request: mark the 6 rows, then ask "which years, which Arduino boards, what did they share". The answer should be grounded in the posts Hue found, with the original kept. It is not built. What exists is only the zero-token fact lookup.
2. **Offers / buttons ("oh, about this kind of information").** `--offers` exists in the terminal only. Mirror has no Years · Who · Videos · Devices · Principles buttons.
3. **Connecting a line to other principles.** Not built. It needs step 1.
4. **Video and audio as sources.** Not built. Hue searches only text: forum `thread.json` plus `.md`/`.txt` files. It has no film transcripts with ▶ timestamps, even though Mirror already plays them.
5. **Matching on meaning.** Not built. A reworded summary line finds nothing; only exact quotes or exact 6-word runs match.
6. **The report-card triad.** `features/hue.feature` and the `mirror.feature` scenarios exist. The `.session.md` audit trail (with the resume block) and the RESULT delivery record were never written. That breaks the global rule.

## Built but never verified on screen
- **Hue on the glass:** the right-click ▸ Hue this panel. The log shows it ran, and Esa's screenshot showed the panel. A *successful* hue (a real source line on the glass) has never been seen.
- **Resize grip** at the panel's top-left corner. Untested.
- **Copy link** in the panel header. Untested.
- **⌘C on highlighted answer text.** Fixed on the assumption that the glass caught ⌘C. Untested.
- **Clicking a source file link** should open it in its app. Untested.

## Wrong calls made along the way (fixed)
- Built a terminal tool when Esa meant Mirror.app. I didn't ask, and I didn't know Mirror's selection → Ask Claude flow existed.
- The search was scoped to EVGRAY only, and I did not say so clearly. Fixed: Hue now searches the whole archive.
- The "no source" message said "forum archive", which kept the EVGRAY impression alive. Fixed.
- Mirror booting into an empty or broken player had two causes: saved viewer mode and a leftover ▶ answer. Fixed and verified by screenshot.

## Known weak spots still in the code
- Topic-id matches still sometimes attach the thread's *opening* post date rather than the exact reply (e.g. the Samsung line shows 2021-04-13 vs posts from 2021-05-29/30).
- Handles are not linked to real names: MkJekyll ↔ Konzen, leefarrand@ ↔ Lee Farrand.
- An archive search costs about 10 s per selection. There is no cache and no progress indicator beyond "Hueing your selection…".
- The `.hued.md` file in merlib-dump/correspondence/evgray was made by the old EVGRAY-only, first-post-picking version for some rows. It is stale.

## Outside Hue
- **GIMME ledger:** I merged 3421/5127. I did *not* look for the cause: which tool wrote "Shell cwd was reset…" into a title. Other rows may be corrupted the same way. The check found 0 remaining instances of that string, but other harness strings were not searched.
- The `features/*.feature` files and `analysis/` files that are untracked in the apple repo belong to other sessions. I left them alone, per the multi-agent rule.

## Suggested order
1. Do the `.session.md` + RESULT for Hue (owed by rule).
2. One verified successful Hue on the glass (screenshot).
3. Build the question step on the marked lines.
4. Add the offer buttons.
5. Add film transcripts as a source.

## Update 2026-12-21 (Esa chose 1, 3, 4, 5)
- 1 report card: done (`features/hue.session.md` + RESULT lines), 0eacdd95.
- 3 ask about marked lines: built (hue-ask: links → Archive Claude with the lines + Hue's findings), untested on screen. 550bed29.
- 4 offer row: built (hue: links re-hue with one facet), untested on screen. 550bed29.
- 5 films as a source: built + verified in terminal (Bedini 8sVLtbuWZLU 4:34). 550bed29.
- Still open: meaning-based matching; handle ↔ name; first-post date drift; stale .hued.md; on-screen verification of everything in Mirror.
