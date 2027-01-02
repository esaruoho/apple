# Report card: write actions of reminders-exporter and stickies-exporter (2027-01-02)
# Session: features/exporter-writes.session.md
# Innards: reminders-exporter/scripts/reminders_exporter.py, stickies-exporter/scripts/stickies_exporter.py, bin/hey-sal
Feature: Add and finish reminders, and change stickies, from the command line
  @built @hw-verified
  Scenario: create a reminder with list, due time, alert, notes and priority; complete it; reopen it
    # eventkit(), EVENTKIT_JS; read back from the Reminders database; 0.2 to 0.4 s each
  @built @hw-verified
  Scenario: `reminders-editor` is the same program under a name that fits; `reminders-exporter` still works
    # reminders-exporter/scripts/reminders-exporter, bin/reminders-editor
  @built @hw-verified
  Scenario: without EventKit permission the same goes through AppleScript
    # CREATE_AS, COMPLETE_AS; run live before EventKit was added (32 s, 86 s, 75 s)
  @built @untested
  Scenario: --flagged together with EventKit
    # FLAG_AS
  @built @sim-verified
  Scenario: words that match several reminders change nothing and list the candidates
    # pick_reminder(); bin/test-exporter-writes
  @built @hw-verified
  Scenario: create, append to and delete a sticky while Stickies is open
    # StickiesClosed, window_entry(), appended_rtf(); seen in the app, the other notes byte for byte the same
  @built @sim-verified
  Scenario: without --write nothing changes; every real note reads back right after an append
    # bin/test-exporter-writes, on a scratch copy
  @built @sim-verified
  Scenario: Hey Sal "remind me to ..." uses reminders-exporter create
    # bin/hey-sal i_remind_me(); the spoken route was not tried
