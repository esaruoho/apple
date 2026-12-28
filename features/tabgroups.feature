# Implementation: bin/tabgroups, bin/tabgroup-ax.swift, bin/test-tabgroups
Feature: tabgroups - see, untangle and edit Safari's Tab Groups

  @built @hw-verified
  Scenario: Look without touching Safari
    When I run "tabgroups", "show", "find", "dupes" or "plan"
    Then a snapshot of SafariTabs.db is read and Safari is not contacted
    # cite: bin/tabgroups load surplus make_plan

  @built @hw-verified
  Scenario: Switch a window to a named group with no keystrokes
    When tabgroup-ax opens a group in a separate window
    Then the picker's identifier confirms the group
    And a tab made there by AppleScript is saved in that group, and closing it removes it
    # verified by hand 2026-12-25 with one throwaway tab
    # cite: bin/tabgroup-ax.swift open

  @built @sim-verified
  Scenario: Add, remove, move, apply
    Then nothing changes without --yes
    And a move removes the original only after the new tab is confirmed
    And pinned tabs, the front tab and a group's only tab are never closed
    # cite: bin/tabgroups carry_out remove_tabs; bin/test-tabgroups

  @built @hw-verified
  Scenario: Remove truly empty tabs from real groups
    When I apply the "empty" lines of a plan with --yes
    Then only tabs Safari itself reports as its start page are closed
    # 2026-12-26: 30 removed across 10 groups; every tab compared by id before and after
    # cite: bin/tabgroups address remove_tabs

  @built @hw-verified
  Scenario: Save AI answers without closing any tab
    When I run "tabgroups answers --max 3 --yes"
    Then each answer is a file, and a conversation that fails to load is reported and retried
    # cite: bin/tabgroups save_answers ai_part

  @built @untested
  Scenario: undo and move against the real Safari

  @built @hw-verified
  Scenario: Leave Safari alone while something plays
    Given Netflix is playing in Safari
    Then the playing check returns true
    # cite: bin/tabgroups playing

  @built @hw-verified
  Scenario: One page has many addresses
    Then youtu.be, Shorts, live, embeds, mobile, music and redirect links of one video count as one page
    # cite: bin/tabgroups unwrap video paper key

  @built @hw-verified
  Scenario: Merge groups without reloading a page
    When I run "tabgroups merge <into> <from>... --yes"
    Then every tab keeps its database id, and each move is logged
    And it stops if something starts playing
    # cite: bin/tabgroups move_native; bin/tabgroup-ax.swift move

  @built @untested
  Scenario: Gather a shelf from the piles into a group

  @built @hw-verified
  Scenario: Gather one site from the piles into a group
    Given tabs of one site in several groups and in windows with loose tabs
    When I run "tabgroups gather messenger.com <group> --yes"
    Then exactly those tabs move, checked by address after every batch
    # used for real 2026-12-28 on two sites; every other tab compared by id afterwards
    # cite: bin/tabgroups on_site left_match move_native; bin/tabgroup-ax.swift move

  @built @hw-verified
  Scenario: Make a new Tab Group by name
    When I run "tabgroups new <name> --yes"
    Then an empty group with that name exists and the temporary window is closed
    # gather making a missing group by itself uses the same code, only dry-run so far
    # cite: bin/tabgroups new_group; bin/tabgroup-ax.swift create

  @built @sim-verified
  Scenario: A closed window's tabs can be listed again
    Given a snapshot is taken at most every 15 minutes by session-checkpoint
    When a window with loose tabs is gone
    Then "tabgroups lost" lists its pages
    # cite: bin/tabgroups snapshot vanished

  @built @hw-verified
  Scenario: See every tab on one dark page
    # cite: bin/tabgroups see

  @todo
  Scenario: File the remaining pages by subject
    # word matching is only confident about a handful; needs page meaning, not just titles
