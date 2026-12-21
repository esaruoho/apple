# Hue — session

## How to get back

- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/280e2872-5751-450f-afa0-90933e2f0e09.jsonl
- Session ID: `280e2872-5751-450f-afa0-90933e2f0e09`
- Resume: `claude --resume 280e2872-5751-450f-afa0-90933e2f0e09`
- Transcript session timestamp: `2026-12-19T11:54:56.831Z`, verified from the transcript's first entry.
- Card: [hue.feature](hue.feature).

Esa asked, from a screenshot of an EVGRAY/Arduino answer, for a professional way to work on a reply's *result* rather than re-prompting. The idea: mark a few lines, keep them without loss, and "hue" them with what we already know: years, who, attachments, videos, devices, connections to other principles.

The first build was a terminal tool, `bin/hue`. It does a zero-token lookup of the facts under each line against the EVGRAY groups.io mirror. Esa corrected the intent: it was meant to be visual, inside Mirror.app. Hue was then added to Mirror's right-click menu on glass selections, next to Ask Claude. The answer appears in the reply panel.

Testing on screen exposed real Mirror bugs, which were fixed along the way:
- the panel opened behind the frozen-glass overlays;
- a saved viewer mode booted Mirror into an empty player;
- a leftover ▶ answer from the host auto-played a missing clip at launch;
- the panel could not be resized or copied, and ⌘C was swallowed by the glass.

The launch fix was verified by screenshot. The others are marked untested.

Esa caught that Hue was scoped to EVGRAY only. The search was widened: forum posts first, then one exact-phrase `rg` pass over merlib-dump and convey-packs, ranking primary sources first. Verified on a Russell quote → *Secret of Light* text line 374. A duplicate GIMME ledger row (3421/5127) whose title contained leaked harness text was merged in the same session.

On 2026-12-21 Esa asked for a confession of what was undone (`analysis/hue-mirror-open-items-2026-12-21.md`) and chose items 1, 3, 4 and 5. This session added:
- films as a source: word-timed transcripts → ▶ links to the exact second, verified on Bedini;
- the offer row, which re-hues the same lines with one kind of fact;
- the Ask Claude step, which sends the lines plus Hue's findings with a preset or custom question;
- this card.

markdown-it was silently dropping file:// links; its validateLink was relaxed, and javascript/vbscript/data stay blocked. The renderer was tested headlessly in node. The live panel with offers and asks has not been seen on screen.
