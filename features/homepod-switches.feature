# FEATURE CARD: HomePod switches and Room Report
# Code     : bin/homepod-switches, bin/room-report, bin/test-homepod-switches
# Session  : features/homepod-switches.session.md
# Why      : painpoints/HOMEPOD-001-no-shortcuts-on-the-homepod.md
# Grades   : @runtime-verified = ran and seen; @untested = needs the real HomePod or iPhone

Feature: A HomePod starts a Mac's scripts and speaks the result, with no iPhone

  @runtime-verified
  Scenario: Room Report says the room's temperature and humidity
    When I run `bin/room-report`
    Then it prints one calm sentence from the newest calibrated reading
    And it says so if the reading is an hour old or more

  @runtime-verified
  Scenario: Quiet is the default
    Given I have not run `homepod-switches loud`
    When a switch turns on
    Then the speech is saved to a file and no speaker is contacted

  @runtime-verified
  Scenario: A HomeKit controller pairs, turns the switch on, and the report is made
    When I run `bin/test-homepod-switches --pair`
    Then a pretend iPhone pairs with a temporary switch and turns it on
    And the report is written to a file and the switch springs back off
    # Controller is aiohomekit, not Apple's Home app

  @runtime-verified
  Scenario: The HomePod is found and needs no AirPlay pairing
    When I run `homepod-switches find`
    Then the HomePod mini is listed with "pairing: NotNeeded"

  @untested
  Scenario: The HomePod speaks the report
    Given `homepod-switches loud`
    When a switch turns on
    Then the HomePod plays the speech over AirPlay

  @untested
  Scenario: Siri on the HomePod turns the switch on
    Given the switch was added once in the Home app and `homepod-switches serve` is running
    When I say "Hey Siri, turn on Room Report"
    Then I hear the report, with no iPhone involved
