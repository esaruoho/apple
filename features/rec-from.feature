# REPORT CARD: rec-from. Film with any camera and microphone, on this Mac or on the Mac Mini.
# Thinkspace: features/rec-from.session.md
# Innards: bin/rec-from · bin/recburn (--inputs, --from) · convey/convey/actions/webcam-capture-worker.sh (serve_rec_requests)
# Tests: convey/test_rec_from.py (both real programs, a pretend camera)
# Result: direct push to main, no PR; commits in the session file.

Feature: Any camera and any microphone, wherever it is

  @built
  Scenario: see what there is
    When I run "recburn --inputs"
    Then the cameras and microphones of this Mac and of the Mac Mini are listed, without the virtual ones
    And a Mac Mini that has not been heard from for 15 minutes is said to be so
    # cite: bin/rec-from inputs(). Run on this Mac 2027-01-01: one camera and one microphone on each computer.

  @sim-verified
  Scenario: film on the Mac Mini from here
    When I run "recburn --from insta360" and end it with Ctrl-C
    Then the film comes back here with picture and sound, and a copy stays on the Mini's archive drive
    # cite: bin/rec-from film_mini(); webcam-capture-worker.sh serve_rec_requests()
    # 2027-01-01 20:30, the real Insta360 Link 2: 4 s without sound, began 8 s after asking, 1080p, back at once.
    # Its microphone, and Ctrl-C against the real Mini, are not tried yet.

  @sim-verified
  Scenario: the Mini's watchdog does not cut a talk in half
    Then while filming the heartbeat says "filming" with no cameras, and the stills wait
    # cite: webcam-guardian.sh prod_check() returns when cams is empty

  @sim-verified
  Scenario: what goes wrong is said
    Then a missing camera, a microphone that may not be used, and a Mini that does not answer are each said in words
    And a request older than two minutes starts nothing: nobody is standing there any more

  @built @untested
  Scenario: film with a camera on this Mac
    # cite: bin/rec-from film_here(). Not run with Esa's camera.

  @note
  Scenario: camera and microphone must be on the same computer
    # two computers have two clocks; sound and picture would drift apart
