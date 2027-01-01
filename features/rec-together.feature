# REPORT CARD: rec-together. Many films of one moment, lined up by their sound, and one film cut from them.
# Thinkspace: features/rec-from.session.md
# Innards: bin/rec-together. Tests: convey/test_rec_together.py, convey/test_rec_from.py
# Result: direct push to main, no PR.

Feature: It is not good luck any more

  @sim-verified
  Scenario: every film begins at the same moment
    Given films from any cameras and phones that heard the same talk
    Then lined-up/ holds each of them whole, black until that camera had begun
    And a clock that runs fast is put right (60 millionths, over ten minutes)
    # cite: place(), line_up(), whole()

  @sim-verified
  Scenario: what did not hear the same thing is not forced
    Then it is placed by the clocks if there are any, which is said, and it stays out of the cut film unless asked for
    # cite: line_up(), choose()

  @sim-verified
  Scenario: one film
    Then the camera changes at pauses in the talking, every 5 to 14 seconds, and the same sound goes all through
    And "Camera two." said on its own changes to it and stays; "All cameras." lets go
    # cite: choose(), orders(), pauses(), together()

  @note
  Scenario: ffmpeg's own sound encoder is not used
    # "aac" at 192k on one channel looped for ever on a test talk (2027-01-01); aac_at is Apple's.
