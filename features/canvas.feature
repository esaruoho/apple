# Report card: canvas/Canvas.swift + bin/canvas (2027-01-01)
# Session: features/canvas.session.md   Page: wiki/concepts/canvas.md
Feature: An empty screen, one window at a time, found by what is in it
  @built @hw-verified
  Scenario: only the window you are in is visible, without a command and without taking the keyboard
    # canvas/Canvas.swift Model.only(), Curtain.slide(); 67 windows open, 1 above the curtain; screenshot checked
  @built @sim-verified
  Scenario: going to another window shows that one instead; a dialog keeps its window; a background app cannot take over
    # canvas/Canvas.swift settle(); CANVAS_TEST=rules
  @built @hw-verified
  Scenario: `canvas find` searches the open terminals, Claude sessions and Safari tabs
    # bin/canvas read_all(), find(); 35 terminals and 982 tabs
  @built @sim-verified
  Scenario: Safari page text is found for tabs that are or were in front, and kept in memory only
    # bin/canvas safari(); bin/test-canvas
  @built @sim-verified
  Scenario: findterm reads only the new lines of a transcript, with the same result as a full read
    # bin/findterm transcript_texts(); compared on 14 real transcripts
  @built @untested
  Scenario: the search box in daily use: shortcut, type, Enter, the chosen window appears alone
  @built @untested
  Scenario: windows of other apps, after Accessibility is allowed
  @built @untested
  Scenario: iTerm2
  @built @sim-verified
  Scenario: two displays each keep their own window; a full-screen display is never covered
    # canvas/Canvas.swift plan(), displays(), fullScreenDisplays(); CANVAS_TEST=rules (laptop + TV cases)
    Given SayTV is full screen on the Apple TV
    When Terminal is in front on the laptop
    Then SayTV stays visible on the TV
  @built @untested
  Scenario: the same on a real AirPlay display
