# Report card — BookScan ("show the book to the agent")
# Implementation: bookscan/BookScan.swift · bookscan/build.sh · bin/bookscan
# Idea: wiki/apple-could-do-it/show-the-book.md
Feature: Wave the iPhone at book pages and get a live, searchable PDF

  @built @hw-verified
  Scenario: The scanner starts, watches the camera, and finishes cleanly
    Given BookScan.app is built with NSCameraUseContinuityCameraDeviceType
    When I run "bookscan smoketest --device FaceTime" and type q
    Then it reports the camera and resolution, shows "looking for a page"
    And it writes <name>.pdf and <name>.txt  # verified 2026-12-16 on FaceTime HD 1552×1552

  @built @untested
  Scenario: A steady, new page is captured and announced
    Given a page fills at least 12% of the view and holds still for 0.6 s
    And fewer than 60% of its words match the previous page
    Then it is perspective-flattened and saved as pages/NNNN.jpg
    And a "Tink" plays and "next page!" is printed (spoken with --say)

  @built @untested
  Scenario: The same page is not captured twice
    Given the page just captured is still in view
    Then the status reads "same page as last — turn the page"

  @built @untested
  Scenario: The PDF grows live and is searchable
    Then after each capture an accurate Vision OCR pass runs off the camera thread
    And the whole PDF is rewritten with an invisible text layer, JPEGs passed through

  @built @untested
  Scenario: Undo, pause, finish
    Then "u⏎" removes the last page, "p⏎" pauses, "q⏎" or Ctrl-C writes the final PDF

  @untested
  Scenario: Continuity Camera from the iPhone
    Then the iPhone is listed by "bookscan --list" and picked automatically
    # Known ceiling: Continuity Camera frames ≈1920×1440 (see sensor-snapshot/iphone-photo.swift)

  @todo
  Scenario: Two-page spreads split at the gutter; convey ocr-submit on finish

  # 2026-12-19 — record the iPhone SCREEN (iPhone Camera app) instead of Continuity Camera
  @built
  Scenario: bookscan --screen scans from the wired iPhone's screen
    Given the iPhone is plugged in by USB, unlocked and trusted, with the Camera app open
    When I run "bookscan <name> --screen"
    Then kCMIOHardwarePropertyAllowScreenCaptureDevices is set and the muxed screen device is used
    And I frame/focus the page in the iPhone Camera app while BookScan captures steady new pages
    And the device's format is left as delivered (no activeFormat change in screen mode)

  @sim-verified
  Scenario: bookscan --list shows the iPhone screen
    Then it lists "esaiPhone16Pro [iPhone/iPad screen — use --screen]" (verified 2026-12-19)

  # 2026-12-19 — engine split (analysis/glassmirror-bookscan-architecture-2026-12-19.md)
  @sim-verified
  Scenario: The scanning core is one shared engine
    Given shared/BookScanEngine.swift holds steady/new-page detection, flatten, upright, OCR, PDF/TXT, undo
    Then bookscan/main.swift (CLI + window) and GlassMirror both drive the same engine
    And bookscan/tests/run.sh feeds synthetic pages headlessly: capture once, no duplicate while held,
      re-arm on page turn, undo, re-capture, TXT has both pages, PDF + 2 JPEGs written — 8/8 pass
    And bookscan/build.sh refuses to finish if that test fails

  @built
  Scenario: Fixed-geometry crop for the iPhone Camera app (engine.cropRect)
    Then frames can be cropped to a normalised rect before analysis (never by brightness)

  @sim-verified
  Scenario: addStill — a deliberate photo always becomes a page
    Then BookScanEngine.addStill skips steadiness/duplicate checks, flattens, uprights and OCRs it
    And bookscan/tests/run.sh checks it (10/10 pass, 2026-12-19)
