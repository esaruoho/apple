# ============================================================================
# REPORT CARD — screen + system-audio recording without a loopback driver
# ============================================================================
#
# WHAT THIS CARD SPAWNS
#   Codespace : bin/screen-audio-record.swift (source) + bin/screen-audio-record
#               (compiled binary; swiftc -O, frameworks ScreenCaptureKit/AVFoundation/
#               CoreMedia/CoreGraphics/AppKit), bin/rec (one-word launcher wrapper),
#               commands/screen-audio-record.md + commands/rec.md (slash pointers),
#               topbar/AppleToolbox.swift (🧰 ▸ "Record Screen & Audio" toggle:
#               recordScreenAudioToggle + recDefaultOutPath + screenRecProc state).
#   Thinkspace: features/screen-audio-record.session.md (the spawning conversation).
#   Areaspace : OWNS = capturing a display's video AND audio-off-the-system-engine into
#               one .mov via ScreenCaptureKit, with the audio scoped either to a single
#               app (SCContentFilter including that app) or to the whole display, plus
#               optional native mic as a 2nd track. MUST NOT TOUCH = installing any
#               virtual audio device, driving the ⌘⇧5 GUI, or muxing via ffmpeg — the
#               whole point is zero third-party, Apple-framework-only.
#
# WHY THIS CARD EXISTS
#   Esa: record the screen AND an audio app's OUTPUT at once, and "the answer is not
#   'let it play via speaker and go into microphone', that's junk". QuickTime / ⌘⇧5
#   only offer a MICROPHONE picker — Apple omits system audio from the built-in
#   recorder ON PURPOSE, forcing a fake-mic loopback (BlackHole/Loopback). The
#   capability DOES ship in the OS: ScreenCaptureKit's SCStreamConfiguration.capturesAudio
#   pulls audio straight off the system audio engine, and an app-scoped SCContentFilter
#   captures ONLY that app's sound. This tool surfaces it as a terminal command.
#
# REPORT-CARD LEGEND
#   @hw-verified  compiled AND run live on this Mac (macOS 15.6.1); output inspected.
#   @built        wired + compiles; the specific branch was not exercised live.
#   @note         a documented boundary, not an executable claim.
#
# RESULT
#   Two direct-pushes to main, no PR.
#   Ship 1 (commit 412fccd): bin/screen-audio-record.swift + binary,
#     commands/screen-audio-record.md, features/screen-audio-record.feature + .session.md.
#   Ship 2 (commit eeb9b9e): --out-optional default, bin/rec launcher, commands/rec.md,
#     AppleToolbox "Record Screen & Audio" toggle.
#   Ship 3 (commit 264a8fd): default now the CURRENT folder (cwd), not ~/Videos; `rec`
#     mirrored to standalone PUBLIC repo esaruoho/apple-rec (~/work/apple-rec) —
#     self-bootstrapping rec + build.sh + README + MIT LICENSE. Standalone canonical
#     on divergence (same rule as apple-energy / sessions).
#   Ship 4 (commit 4f47a4c): live mic toggle (SIGUSR1 + SCStream.updateConfiguration),
#     --mic start state, --reveal (open -R). AppleToolbox: ⌃⌥⌘R start/stop toggle with a
#     Sound-only / Sound+Mic chooser (NSAlert), ⌃⌥⌘M live mic toggle, files → ~/Movies.
#   Ship 5 (5f75463, 1705700): --pip webcam picture-in-picture (Core Image over SCK →
#     pixel-buffer adaptor), CIRCLE by default (CIRadialGradient mask, 0.16 of width);
#     --burn one-command pipeline (chains rec-audio flatten + rec-subtitle burn on stop,
#     transcription on the Mini by default / --burn-local here). AppleToolbox chooser gained
#     a "🎥 Include webcam" checkbox. Full detail: features/rec-pipeline-report.md.
#   Live build machine: macOS 15.6.1 (24G90), display 1512x982 @2x.
# ============================================================================

Feature: Record screen + system audio to one .mov with no loopback driver

  @hw-verified
  Scenario: single-app audio isolation captures screen + only that app's sound  (ran live)
    Given Renoise was running and audible on this Mac
    When `screen-audio-record --app Renoise --out <path>` ran for ~6s then got Ctrl-C (SIGINT)
    Then it built an SCContentFilter(display:including:[Renoise], exceptingWindows:[])
    And SCStreamConfiguration.capturesAudio=true with excludesCurrentProcessAudio=true
    And it muxed via AVAssetWriter(.mov) into ONE file with TWO tracks
    And AVFoundation probe confirmed: duration 5.48s, video codec avc1 (H.264) 3024x1964,
      audio codec 'aac ' — no microphone, no BlackHole, no virtual cable
    # cite: bin/screen-audio-record.swift start()/setupWriter()/stream(_:didOutputSampleBuffer:of:)

  @hw-verified
  Scenario: Ctrl-C stops cleanly and finalizes a playable file  (ran live)
    Given a recording in progress
    When SIGINT arrives
    Then a DispatchSource signal handler (SIGINT set to SIG_IGN first) calls finish() once
    And finish() calls stream.stopCapture, marks every writer input finished, then
      writer.finishWriting and prints "✓ saved <path>" only on .completed
    And a re-entrant guard (finishing flag) makes a second Ctrl-C a no-op
    # cite: installSignalHandler() + finish()

  @hw-verified
  Scenario: --list enumerates displays and audible apps  (ran live)
    Given screen-recording permission is granted to the launching terminal
    When `screen-audio-record --list` runs
    Then it prints each display with index + WxH + displayID
    And each running application once (deduped) with its bundle id, for use as --app <name>
    # cite: listContent(); ran live — 1 display + ~35 apps incl. Renoise (com.renoise.renoise)

  @built
  Scenario: whole-display capture with all system audio
    Given no single app is named
    When `screen-audio-record --system-audio --out <path>` runs
    Then the filter is SCContentFilter(display:excludingWindows:[]) — full display, all audio
    And omitting BOTH --app and --system-audio is a hard error (must choose a scope)
    # cite: start() filter branch — @built: compiles + logic verified, this branch not run live

  @built
  Scenario: optional microphone as a second audio track
    Given --also-mic is passed
    When recording starts
    Then SCStreamConfiguration.captureMicrophone=true (native macOS 15+ mic capture, no
      AVCaptureSession) and a SECOND AVAssetWriterInput(.audio) receives .microphone buffers
    And QuickTime plays the system-audio track by default; the mic is a selectable 2nd track
    # cite: setupWriter(mic:) + stream() .microphone case — @built: not exercised live

  @hw-verified
  Scenario: --out omitted writes into the CURRENT folder  (ran live)
    Given no --out is passed
    When recording starts
    Then Recorder.defaultOutPath() = FileManager.currentDirectoryPath + "/" +
      yyyy-MM-dd-HH-mm-ss.mov — the file lands in whatever folder you ran the command from,
      NOT a hardcoded ~/Videos
    And a live `rec` run from a scratch dir wrote <that-dir>/2026-07-02-01-24-38.mov —
      probe confirmed 2.99s, video avc1 3024x1964, audio 'aac ', and no orphan process left
    # cite: Recorder.defaultOutPath() + start()
    # NOTE: the AppleToolbox toggle passes an EXPLICIT --out ~/Videos/<ts>.mov because a
    # menu-bar app has no meaningful cwd (it is "/"); only the CLI default follows cwd.

  @hw-verified
  Scenario: rec is the one-word terminal launcher  (ran live)
    Given `bin/rec` on PATH
    When `rec` runs with no args
    Then it exec's `screen-audio-record --system-audio "$@"` → whole screen + all system
      audio → ~/Videos/<timestamp>.mov, Ctrl-C stops
    And `rec --app <name>` passes through and single-app audio wins over --system-audio
      (start() checks appName first)
    # cite: bin/rec; ran live — wrote+finalized a .mov under ~/Videos

  @built
  Scenario: AppleToolbox 🧰 ▸ Record Screen & Audio is a start/stop toggle
    Given the menu-bar app is running
    When the row is clicked and screenRecProc is nil
    Then it spawns `screen-audio-record --system-audio --out ~/Videos/<timestamp>.mov`,
      retains the Process in screenRecProc, notifies "Recording…", and the row relabels
      to "⏹ Stop Recording (→ ~/Videos)"
    When clicked again
    Then it sends SIGINT via Process.interrupt() so the recorder finalizes the .mov,
      clears screenRecProc, and notifies "Recording saved <name>"
    # cite: recordScreenAudioToggle() + recDefaultOutPath() + menu row in rebuildMenu()
    # @built: compiled + deployed live (build.sh, menu-bar relaunched); the same binary
    # + --system-audio --out path is @hw-verified via rec, but the click itself and the
    # interrupt()-from-AppleToolbox path were not GUI-driven in this build session.

  @hw-verified
  Scenario: mic toggles on/off live during a recording via SIGUSR1  (ran live)
    Given a recording started with the mic OFF
    When the process receives SIGUSR1 (kill -USR1 <pid>)
    Then toggleMic() flips micOn, sets cfg.captureMicrophone, and calls
      SCStream.updateConfiguration(cfg) so the mic hardware actually starts/stops
    And mic sample buffers are written to a SECOND audio track only while micOn is true
    And a live run (start off → USR1 on → 3s → USR1 off → SIGINT) produced a 5.25s .mov
      with THREE tracks: video avc1 + system-audio aac + a mic aac track — verified by probe
    # cite: toggleMic() + installSignalHandler() SIGUSR1 source + stream() .microphone gate

  @hw-verified
  Scenario: an unused mic track does not break finalization  (ran live)
    Given a recording where the mic was never turned on
    When it stops
    Then AVAssetWriter drops the zero-sample mic input — the .mov has just video +
      system-audio (verified: 2.68s, 2 tracks, clean finalize, no orphan)
    # cite: setupWriter() always adds micInput; finish() marks it finished regardless

  @hw-verified
  Scenario: --reveal opens the file in Finder on finalize  (ran live)
    Given --reveal is passed
    When the writer completes
    Then it runs `open -R <path>`, which opens the containing folder with the file selected
    And a live run confirmed Finder was invoked on the saved .mov
    # cite: finish() reveal branch

  @built
  Scenario: AppleToolbox ⌃⌥⌘R start/stop with a Sound-only vs Sound+Mic chooser
    Given the menu-bar app is running (⌃⌥⌘R registered — verified: no registration-failure log)
    When ⌃⌥⌘R (or the menu row) fires and nothing is recording
    Then askRecordMode() shows an NSAlert: "🔊 Sound only" / "🔊 + 🎤 Sound + Mic" / Cancel
    And the choice spawns screen-audio-record --system-audio --reveal --out ~/Movies/<ts>.mov
      (+ --mic if chosen); a second ⌃⌥⌘R SIGINTs it → finalize + Finder reveal
    # cite: recordScreenAudioToggle() + askRecordMode() + startScreenAudioRecording() + id=9 hotkey
    # @built: compiled + deployed (menu-bar relaunched, hotkey registered clean); the GUI
    # click / modal / global-keypress were not driven headlessly this session. The spawned
    # command IS the @hw-verified recorder path.

  @built
  Scenario: AppleToolbox ⌃⌥⌘M toggles the mic live during a recording
    Given a recording is in progress
    When ⌃⌥⌘M (or the "🎤 Mic: …" menu row) fires
    Then toggleRecordMic() sends kill(pid, SIGUSR1) to the recorder, flips recMicOn, and the
      menu row relabels ON⇄OFF
    # cite: toggleRecordMic() + id=10 hotkey + rebuildMenu() mic row
    # @built: same as above — SIGUSR1 delivery is @hw-verified via CLI; the AppleToolbox
    # kill() path + keypress were not GUI-driven this session.

  @hw-verified
  Scenario: --pip bakes the webcam into a corner as a circle  (ran live)
    Given --pip (default shape circle, --pip-square for a rectangle)
    When recording, Then each screen frame is composited with the webcam corner via Core Image
      (center-crop → CIRadialGradient circular mask) and appended through an
      AVAssetWriterInputPixelBufferAdaptor; degrades to screen-only if no camera/access
    And a live run showed a circular speaking-head in the corner at 0.16 of screen width
    # cite: setupCamera() + compositePiP(); verified: extracted frame shows the circle (live face)

  @built
  Scenario: --burn runs the whole pipeline in one command
    Given --burn (or --burn-local)
    When recording stops (after auto-flatten)
    Then makeSubtitledVersion() shells to the co-located rec-subtitle --burn (+ --mini unless
      --burn-local) → <name>-subtitled.mov, revealed if --reveal
    # cite: makeSubtitledVersion(); @built — mirrors the @hw-verified auto-flatten chain; the
    # transcribe→burn was verified via rec-subtitle directly, not through this spawn.

  @hw-verified
  Scenario: on-stop summary reports the recording length and mic status  (ran live)
    Given a recording (any mode)
    When it stops (Ctrl-C, q+Enter, or SIGINT)
    Then the recorder prints "✓ saved <path>  ·  length M:SS[· mic recorded]", where the length
      is (lastPTS − firstPTS) of the video timeline tracked during capture — not a re-read of the
      file — and " · mic recorded" appears only if the mic was ever hot this session
    And an 18s smoke capture printed "✓ saved ./smoke.mov  ·  length 0:18"
    # cite: firstPTS/lastPTS tracked in stream(_:didOutputSampleBuffer:of:) + formatDuration() +
    #       finish() print; @hw-verified via scratchpad smoke.mov

  @hw-verified
  Scenario: start banner states plainly whether the mic is recording  (ran live)
    Given the recorder just started
    Then it prints "🎤 microphone: ON — your voice IS being recorded" (mic hot, e.g. recburn)
      or "🎤 microphone: off — system audio only (kill -USR1 <pid> to turn on)"
    # cite: micLine in startCapture callback; @hw-verified (smoke run showed the off line)

  @built
  Scenario: q + Enter stops the recording as an alternative to Ctrl-C
    Given a recording running in a TTY
    When the user types q (or "quit"/"stop") + Enter
    Then a background stdin reader calls finish(); on non-TTY stdin (AppleToolbox launch) the
      reader hits EOF and no-ops, leaving Ctrl-C / SIGUSR1 as the controls
    # cite: installQuitWatcher(); @built — SIGINT path is @hw-verified, the keypress path is logic-only

  @note
  Scenario: Sequoia re-prompts screen-recording permission
    Given macOS 15 asks weekly / after reboot for screen recording + screenshots
    Then any ScreenCaptureKit tool inherits that prompt; the code cannot suppress it —
      approve the launching terminal (iTerm) once when the OS asks

  @built @untested
  Scenario: The terminal says when frames are being dropped, and names the thief
    Given frames can be lost in three places, all previously SILENT
    When the written frame rate falls below 80% of --fps, or a PIP webcam drops under 10fps
    Then a warning names the count, the reason, and the top CPU processes
    # Esa: "can recburn not just tell me on the terminal that something is killing the framerate".
    # It could not. The three silent drops: SCFrameStatus != .complete; videoInput
    # isReadyForMoreMediaData false (encoder starved); and compositeFrame() bailing on the same
    # check for --pip. A silent drop is the worst kind — the recording only looks bad afterwards.
    # Real-world cause found the same day: Spotlight bulk-indexing PDFs — mds_stores at 97% with
    # CGPDFService workers at 85-95% each, plus spotlightknowledged running away for 21 HOURS at
    # ~99% of a core, and Finder walking node_modules/target trees under ~/work. The warning names
    # these and suggests `sudo mdutil -a -i off` while recording.
    # Sampled every 3s, warns at most every 6s, and only shells out to `ps` when already degraded,
    # so the diagnostics cannot themselves cost frames.
    # @untested: compiles and the counters are wired at all five sites, but I have NOT yet forced a
    # drop and seen the warning fire.
    # → hBump(), startHealthMonitor(), checkHealth(), topCPU()

  @hw-verified
  Scenario: choose the microphone
    Given --mic-device <id>, with an id from `host/host-listen --list`
    Then SCStreamConfiguration.microphoneCaptureDeviceID is set and the mic track comes from it
    # run 2027-01-01 with a silent virtual microphone: the second audio track is there
