# Report card — GlassMirror.app (glassmirror/GlassMirror.swift, build.sh)
# Session: 2026-12-19, apple repo — "a liquid glass mirror, with nothing in it except that it's a full mirror"
Feature: GlassMirror — a mirror in a pane of Liquid Glass, nothing else

  @hw-verified
  Scenario: The camera fills the window, flipped like a real mirror
    Given GlassMirror.app is launched and camera access is granted
    Then the built-in camera fills the window with aspect-fill
    And the picture is horizontally mirrored (isVideoMirrored = true)

  @built
  Scenario: Liquid Glass frame on macOS 26
    Given macOS 26 or later
    Then the mirror sits inside .glassEffect(.regular) with corner radius 34

  @hw-verified
  Scenario: Frosted fallback before macOS 26
    Given macOS 15 (this MacBook, 15.8.3)
    Then the frame is .ultraThinMaterial, screenshot-verified 2026-12-19

  @hw-verified
  Scenario: Nothing in it
    Then there is no title bar, traffic lights, toolbar or buttons
    And dragging anywhere moves the window
    And Help ▸ GlassMirror Help (⌘?) opens the shared Help + donate panel

  @built
  Scenario: Right-click flips the mirror
    When I right-click the mirror and choose "Flip (mirror)"
    Then isVideoMirrored toggles (Camera.flipped → MirrorView.updateNSView)

  @built
  Scenario: Any camera, including a plugged-in iPhone
    Given kCMIOHardwarePropertyAllowScreenCaptureDevices is set (re-asserted every 5 s)
    Then the right-click Camera list shows webcam, USB, Continuity Camera and muxed iPhone-screen devices
    And a newly connected device takes over the mirror (wasConnectedNotification)

  @untested
  Scenario: Run on the Mini (macOS 26) to see real Liquid Glass
