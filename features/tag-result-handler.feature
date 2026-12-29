# FEATURE CARD: OCR results are filed without touching the original
#
# WHAT THIS CARD SPAWNS
#   Codespace : bin/tag-result-handler (file_without_loss, _convey_owned, handle_ocr_result)
#   Test      : bin/test-tag-result-handler
#   Thinkspace: features/tag-result-handler.session.md
#   Sister    : convey/roundtrip.py _safe_move, _home_trio (convey's own filing step)
#
# RESULT
#   Direct push, no PR. Commits: git log -- bin/tag-result-handler
#   Files: bin/tag-result-handler, bin/test-tag-result-handler,
#          wiki/concepts/finder-tag-pipeline.md

Feature: An OCR result is filed beside its original and nothing is lost
  Until 2026-12-29 this script copied the OCR version over the original PDF.

  @built @sim-verified
  Scenario: The original PDF is never written to
    Given Foo.pdf in the archive and a finished Foo_ocr.pdf in ocr-results
    When the handler files the result
    Then Foo.pdf has the same bytes as before
    And the searchable copy is Foo_ocr.pdf beside it, with the text in Foo.txt

  @built @sim-verified
  Scenario: An older, different text is kept
    Given Foo.txt already exists with other content
    When the handler files the result
    Then the older text is kept as Foo.txt.superseded-<time>

  @built @sim-verified
  Scenario: Convey's jobs are left to convey
    Given the job is listed only in a per-computer ledger, convey-ocr-manifest.host-<name>.jsonl
    When the handler sees its result
    Then it leaves the result alone for convey ocr-collect
