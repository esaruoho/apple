Feature: rest-brain — one registry says which brain answers each hashtag
  Implementation: bin/rest-brain · Registry: ~/.config/rest/brains.yaml
  Design: wiki/concepts/rest-anywhere-design.md (build step 1)

  @hw-verified
  Scenario: A tag is sent to the brain the registry names
    Given "#zb" maps to brain "zbook" (bin/zbook-brain)
    When I run: echo "In one sentence: what is a square wave?" | rest-brain '#zb'
    Then the ZBook answers and stderr says "answered by zbook" (2026-12-11, RayMac)

  @hw-verified
  Scenario: A failing brain falls through to the next one, Apple FM last, retried once
    Given a tag whose first brain exits non-zero
    Then rest-brain tries "fm" next (3/3 answered via the Mini, 2026-12-11)
    And the last brain gets one retry after 3 s (the Mini's FM throws one-off "Generation error (status: 255)")
    And rest-brain exits 75 when every brain fails

  @built
  Scenario: A new device is one registry line, no code
    Given a line "newbox: <command>" under brains and '"#nb": newbox' under tags
    Then rest-brain --list shows "#nb -> newbox > fm"

  @todo
  Scenario: notes-process uses one watcher for every registry tag (notes-dispatch)
  @todo
  Scenario: rest-vault answers tags in an Obsidian vault folder
  @todo
  Scenario: #zb #applefm in one note gives one labelled answer per tag
  @todo
  Scenario: named sessions (#rest @exp001) over a Syncthing queue folder
