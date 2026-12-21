# Report card for bin/background — per-tab Terminal.app / iTerm2 background tint.
# Landed from PR #1 (squash 5c3a4162, re-authored to esaruoho 2026-12-21); fixes below.
Feature: Tint one terminal tab without touching the shared profile

  @built
  Scenario: A tab is found from inside a TUI
    Given `background pink` runs from a child PTY (agy `!`, Claude Code `/background`)
    Then bin/background ancestor_ttys() walks the ps parent chain to the real tab TTY

  @built
  Scenario: iTerm2 reset never paints black
    Given no saved original colour (e.g. /tmp cleared by a reboot)
    When `background reset` runs in iTerm2
    Then iterm_profile_rgb() reads the profile's own Background Color from iTerm2's preferences
    And if the profile is not found, nothing changes and it says so

  @built
  Scenario: -l means list only
    Then `background -l` lists; pastel tints use `--light`

  @untested
  Scenario: Tinting one Terminal.app tab leaves other Clear Dark tabs alone
    # The wiki says setting a tab's colour mutates `current settings of tab` in place. If that is the
    # SHARED named settings set, every Clear Dark tab changes and `reset` re-attaches the mutated set.
    # Test: tint one tab, open a new Clear Dark tab, look at its colour.
