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

  @sim-verified
  Scenario: everything at once
    When I run "recburn --all" and end it with Ctrl-C
    Then every camera and microphone here and on the Mini has filmed, and the phones' films are fetched
    And they are lined up and cut into one film (rec-together.feature)
    And what fails is said and does not stop the rest
    # cite: bin/rec-from film_all(); webcam-capture-worker.sh serve_rec_requests() film_one()
    # convey/test_rec_from.py: this Mac, the Mini and an iPhone on the Mini in one pretend room; 0.0001 s apart after lining up

  @built @untested
  Scenario: a phone on a cable, here or at the Mini
    When I press record on the phone, and stop it at the end
    Then its film is fetched over the cable; nothing on the phone is changed; radios are not used
    And the Mini tells what was plugged in within seconds (queue/webcam-inputs.json)
    # cite: bin/phone-films; webcam-capture-worker.sh fetch_phones() publish_inputs()
    # No phone was on a cable on 2027-01-01. The Mini got libimobiledevice that evening. Android needs USB debugging, and adb on that Mac.

  @built @untested
  Scenario: an RME interface is the sound of the finished film
    Then it is recorded with all its inputs, and the ones that heard something are kept
    And it is chosen first, unless it is silent
    # cite: bin/rec-from is_rme() one_voice(); bin/rec-together clearest(). No RME was connected.

  @built @untested
  Scenario: film with a camera on this Mac
    # cite: bin/rec-from film_here(). Not run with Esa's camera.

  @note
  Scenario: camera and microphone must be on the same computer
    # two computers have two clocks; sound and picture would drift apart
