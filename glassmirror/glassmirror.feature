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

  @built
  Scenario: A phone shows a book the right way round and stays upright
    Given an iPhone is the camera
    Then it starts unflipped (only the built-in webcam starts flipped), so text reads correctly
    And right-click Rotate Left/Right turns the picture 90° and it stays there
    And flip + rotation are remembered per camera (UserDefaults flip.<id> / rot.<id>)
    And "Show Whole Picture" switches to aspect-fit so a full page is not cropped
    # bug 2026-12-19: phone feed came in mirrored (backwards text) and sideways

  @built
  Scenario: Right-click ▸ Scan Book scans from the mirror's own frames
    Given any camera or the iPhone screen is showing
    When I choose Scan Book and hold each page still
    Then shared/BookScanEngine.swift captures, reads and adds it to ~/Documents/BookScan/book-<date>/
    And a capsule on the glass shows the status and page count
    And Take Page Now / Undo Last Page / Pause / Finish Scan are in the right-click menu
    And Finish Scan writes the PDF and opens it (an empty scan folder is removed)
    # one app owns the phone, so viewing and scanning no longer fight over it

  @built
  Scenario: iPhone screen = viewfinder only; the iPhone's shutter takes the page
    Given the source is the iPhone screen and I choose Scan Book
    When I frame + focus in the iPhone Camera app and press its shutter
    Then bin/iphone-import --watch pulls the full-quality original over USB (ImageCaptureCore)
    And BookScanEngine.addStill flattens, uprights, OCRs and appends it as the next page
    # bug 2026-12-19: scanning the screen pixels gave junk — Camera app grid, focus brackets,
    # zoom buttons, finger, ~1000 px (analysis/bookscan-screen-capture-junk-2026-12-19.md).
    # verified: iphone-import works while GlassMirror shows the phone screen; a full book run is still to do.

  @untested
  Scenario: Run on the Mini (macOS 26) to see real Liquid Glass
