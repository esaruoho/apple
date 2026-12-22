# Report card: bin/session-checkpoint (was bin/claude-checkpoint) (2026-12-22)
# Session: features/session-checkpoint.session.md
Feature: Every AI CLI session comes back after a restart, Antigravity (agy) included
  @built @hw-verified
  Scenario: a live agy tab is saved with its conversation ID
    Given agy is running in Terminal and has had at least one message
    When session-checkpoint saves
    Then the snapshot row holds the ID of the conversation file agy has open (_antigravity_id, via lsof)
  @built @hw-verified
  Scenario: `agy --resume <id>` opens that conversation
    # checked with an older conversation in a hidden terminal
  @built @sim-verified
  Scenario: when the agy tab is gone, restore reopens it with `agy --resume <id>` in its folder
    # simulated from a real snapshot with --dry-run; not yet seen after a real restart
  @built @sim-verified
  Scenario: two tabs without an ID in the same folder are both restored, not merged into one
  @built @sim-verified
  Scenario: no snapshot yet gives a message instead of a crash
  @built @hw-verified
  Scenario: the old name claude-checkpoint still works (symlink; the Stop hook in ~/.claude/settings.json uses it)
  @built @untested
  Scenario: restore still ends by running sestit to name the Terminal tabs
    # code carried over unchanged from main in the merge; not rerun after it
  @todo
  Scenario: an agy tab that never had a message has no ID, so it reopens as a new, empty chat
