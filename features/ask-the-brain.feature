# FEATURE CARD: Ask the Brain (Gemini answers on the HomePod)
# Code     : bin/build-ask-the-brain-shortcut.py
# Session  : features/ask-the-brain.session.md
# Wiki     : wiki/devices/HomePod.md
# Grades   : @runtime-verified = ran and seen; @built = made, not yet run; @untested = needs the HomePod

Feature: Ask a question on the HomePod and hear Gemini's answer

  @runtime-verified
  Scenario: Gemini accepts the request the Shortcut is built to send
    When I run `bin/build-ask-the-brain-shortcut.py --check`
    Then it prints a one or two sentence answer about Earth's population
    # Sent by Python from the Mac, same fields; not sent by Shortcuts itself

  @runtime-verified
  Scenario: The Shortcut builds and signs
    When I run `bin/build-ask-the-brain-shortcut.py`
    Then shortcuts/homepod/Ask the Brain.shortcut exists and is signed

  @built @untested
  Scenario: The API key is asked for when the Shortcut is added
    Given the builder leaves the key empty in the file
    When I add the Shortcut
    Then Shortcuts asks "Paste your Gemini API key"

  @untested
  Scenario: The Shortcut answers on the iPhone
    When I run it and type a question
    Then it shows Gemini's answer

  @untested
  Scenario: The HomePod speaks the answer
    Given Personal Requests is on and the iPhone is on the same Wi-Fi
    When I say "Hey Siri, Ask the Brain" and then ask my question
    Then the HomePod reads the answer aloud

  # Brainbox: the same idea answered by Apple's Private Cloud Compute, no API key (2027-01-01)
  @runtime-verified
  Scenario: PCC answers general questions quickly enough to try with Siri
    When two questions go through bin/pcc-brain on the Mini
    Then both answers are right and take 2 to 3 seconds
    # The Mini's route, not the iPhone's Use Model action

  @runtime-verified
  Scenario: Brainbox builds and is signed on the Mini
    When I run `bin/build-ask-the-brain-shortcut.py --pcc`
    Then shortcuts/homepod/Brainbox.shortcut exists and is signed

  @built @untested
  Scenario: Brainbox answers on the iPhone, then through the HomePod
    When I say "Hey Siri, Brainbox" and then ask my question
    Then I hear PCC's answer
