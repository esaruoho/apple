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
