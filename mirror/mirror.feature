# Report card — Mirror.app (mirror/Mirror.swift, mirror/build.sh)
Feature: Mirror — a piece of glass showing the live screen behind it

  @built
  Scenario: Floating borderless glass window, drag to move, edges resize (GlassWindow, isMovableByWindowBackground)
  @built
  Scenario: Shows the region behind it via ScreenCaptureKit, own app excluded (Capture.restart, sourceRect = window frame)
  @built
  Scenario: Follows moves/resizes; switches display when dragged across (Capture.follow)
  @built
  Scenario: F flips into a true mirror; G toggles the sheen; Esc closes; right-click menu
  @built
  Scenario: Shared Help + donate panel (AppHelpView, ⌘?)
  @built
  Scenario: Select text in what the glass sees (VisionKit ImageAnalysisOverlayView, re-read ~1s while hovering, never while a selection is held; ⌘C copies)
  @built
  Scenario: Signed with the Apple Development identity so the Screen Recording grant survives rebuilds
  @untested
  Scenario: Live image renders after Screen Recording grant — blocked on the TCC click
