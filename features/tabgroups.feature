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

  @todo
  Scenario: File the remaining pages by subject
    # word matching is only confident about a handful; needs page meaning, not just titles
