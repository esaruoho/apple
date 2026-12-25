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

  @built @untested
  Scenario: The whole --yes path, and undo, against the real Safari

  @built @hw-verified
  Scenario: Leave Safari alone while something plays
    Given Netflix is playing in Safari
    Then the playing check returns true
    # cite: bin/tabgroups playing

  @todo
  Scenario: File the remaining pages by subject
    # word matching is only confident about a handful; needs page meaning, not just titles
