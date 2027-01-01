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
