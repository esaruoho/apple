# Implementation: bin/tab-hunt (+ symlink bin/annas-hunt)
Feature: tab-hunt — walk every Safari tab on one site, one at a time, in front

  @built @hw-verified
  Scenario: List matching tabs without touching them
    When I run "annas-hunt --list"
    Then every Safari tab whose host contains "annas-archive" is listed, bot-check pages marked ⛔
    # verified 2026-12-15: 57 tabs, 2 stuck on a bot check

  @built @untested
  Scenario: Hunt — each tab in front for N seconds
    When I run "annas-hunt" (or "tab-hunt <site> --secs 45 [--stuck]")
    Then each tab is made current, its window raised, Safari activated, for 45 s
    And ⌘W in Safari closes it and the hunt advances at once
    And a ⛔ tab whose title stops being a bot check is reported "passed" and the hunt advances
    And tabs are found by (window id, URL), so closing tabs never shifts the order
    And Ctrl-C prints a summary: closed / passed / left open / already gone
    # cite: bin/tab-hunt show state main
