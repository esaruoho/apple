# RESULT: Feature commits cb197d1d c509ce1b a13fbe3c 84cc55f1 c918cf3c e76b71ad 27a3e6fe 77d61225 550bed29, direct-push to main, no PR.
# RESULT: Files: bin/hue, mirror/Mirror.swift, mirror/web/reply.html, mirror/mirror.feature, features/hue.feature,
# RESULT:        features/hue.session.md, wiki/concepts/hue-passage-enrichment.md, analysis/hue-mirror-open-items-2026-12-21.md
# Session: features/hue.session.md (claude --resume 280e2872-5751-450f-afa0-90933e2f0e09)
# Report card for bin/hue — tint a marked passage of a model reply with its provenance facets.
# Session: 2026-12-19 apple repo (Esa: "take a line of text and start bolting more content to it ... without loss").
Feature: hue — lossless facet enrichment of a reply passage

  @built @hw-verified
  Scenario: original lines are never altered
    Given a passage on stdin
    Then every input line appears unchanged and in order, facets only on added "↳" lines

  @built @hw-verified
  Scenario: quote match gives year, author, topic, video
    Given the "Confirms: Arduino" passage from the 2026-12-19 EVGRAY sweep
    Then the Donald Haas line gets 2023-02-07/08, topic 96808234 and "1 video"

  @built
  Scenario: weak matches are labelled
    Then a line matched only by author+keywords carries "[author+keywords (weak)]"

  @built
  Scenario: offers
    When run with --offers
    Then it lists which facet kinds (year, who, topic, video, attach, image, link) have hits

  @todo
  Scenario: lines with no quote and no corpus-matching name get no facet (Lee Farrand line, 2026-12-19)
  @built @untested
  Scenario: Ask Claude about the hued lines (2026-12-21)
    Given a hue on the glass
    When I click "Which devices & parts?", "Who, when, what did they share?", "Related principles" or "Your own question…"
    Then the selected lines + everything Hue found go to Archive Claude with that question, told to keep the lines word for word
  @built @untested
  Scenario: offer row (2026-12-21)
    Then the hue panel starts with Offer links (Dates · People · Threads · Videos · Files · Films · All); a click re-hues the same lines with only that kind of fact
  @built @hw-verified
  Scenario: films are a source (2026-12-21)
    Given a quoted phrase spoken in one of the 21 timed film transcripts
    Then the line gets "spoken in ▶ <person> · <film> m:ss" linking play:<film>@<sec> (verified: Bedini 8sVLtbuWZLU 4:34)

  @todo
  Scenario: meaning-based matching for reworded lines (NLEmbedding), not only exact phrases
  @todo
  Scenario: forum handles linked to real names (MkJekyll ↔ Konzen)

  @built @untested
  Scenario: Mirror.app right-click ▸ Hue this renders --md output in the reply panel (mirror/Mirror.swift hueSelection)

  @built @hw-verified
  Scenario: any line, any archive source (2026-12-19 — was EVGRAY-only)
    Given a line not found among forum posts
    Then its quotes (or its longest 6-word run) are searched exactly across ~/work/merlib-dump and ~/work/convey-packs in one rg pass
    And primary sources (sources/, convey-packs/) are listed before our own write-ups, e.g. a Russell quote → secret-of-light text:374
    And Mirror's own lens/ selection log and *.hued.md outputs are excluded
