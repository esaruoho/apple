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
  @todo
  Scenario: an LLM "hue pass" (--ask "which devices, what did they share") that rewrites only the marked passage, grounded in the matched posts
  @todo
  Scenario: select-on-screen trigger (Services menu / hotkey) instead of pbpaste
  @todo
  Scenario: corpora beyond groups.io thread.json (transcripts, PDFs, ledgers)

  @built @untested
  Scenario: Mirror.app right-click ▸ Hue this renders --md output in the reply panel (mirror/Mirror.swift hueSelection)

  @built @hw-verified
  Scenario: any line, any archive source (2026-12-19 — was EVGRAY-only)
    Given a line not found among forum posts
    Then its quotes (or its longest 6-word run) are searched exactly across ~/work/merlib-dump and ~/work/convey-packs in one rg pass
    And primary sources (sources/, convey-packs/) are listed before our own write-ups, e.g. a Russell quote → secret-of-light text:374
    And Mirror's own lens/ selection log and *.hued.md outputs are excluded
