---
description: hue — mark a few lines of a model reply and bolt provenance facets (year, who, thread, video, attachment) under each, losslessly, zero-token.
---
# hue — painting a reply with its knowledge

**Idea (Esa, 2026-12-19):** the professional way to work with text + video + audio + agents is not another prompt, it is working *on the result*. You read a reply, you mark the 6 rows that matter, and you "hue" them: the same text, nothing lost, with the facts we already hold bolted on (which year, which thread, who, was there a video or an attachment).

## Layers
1. **Facet hue (built: `bin/hue`)**: zero-token lookup against the corpus the reply was written from. Evidence order: topic id > exact quote > author+keywords (marked weak). Output is the passage unchanged with `↳` lines under it. `--offers` lists which facets are available ("about this kind of information …").
2. **Question hue (todo)**: `--ask "which years, which Arduino boards, what did they share"`. The LLM rewrites *only the marked passage*, grounded in the posts layer 1 matched. The original stays above it. This is `convey adjust` applied to a span, with the matched posts as context.
3. **Select-on-screen (todo)**: a Services-menu/hotkey entry so selecting text in Terminal is the input.

## Use
    pbpaste | hue
    hue --last --from "Confirms" --lines 6
    hue --offers < passage.txt

Related: `convey adjust`, `convey prism`, `convey transclude`. Card: `features/hue.feature`.
