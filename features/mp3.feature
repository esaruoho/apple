# =============================================================================
# REPORT CARD: any audio file -> 320 kbps MP3 with the same name
#
# WHAT THIS CARD SPAWNS:
#   codespace  — bin/mp3, commands/mp3.md, and two Finder Quick Actions outside
#                the repo: ~/Library/Services/Convert to 320k MP3.workflow and
#                "Convert to 320k MP3_2.workflow" (each only calls bin/mp3)
#   thinkspace — mp3.session.md
#   areaspace  — OWNS: writing <name>.mp3 beside the source file
#                MUST NOT TOUCH: the source file; an existing .mp3 without -f
#
# SESSION:      mp3.session.md
# RESULT:       direct push to main, no PR; see git log -- bin/mp3
#
# WATCH: libmp3lame attached_pic compression_level
#
# RESULT-LOG >> (auto-maintained by the report-card hooks — newest below)
#   2027-01-01  direct-commit  touched: attached_pic
#   2026-12-24  direct-commit  touched: libmp3lame
#   2026-12-24  direct-commit  touched: libmp3lame attached_pic compression_level
# =============================================================================

Feature: mp3 <file> makes a high-quality MP3 with the same name
  As Esa, I want one word that converts any audio file, So that FLACs stop erroring.

  @runtime-verified
  Scenario: a FLAC becomes a 320 kbps MP3
    # cite: bin/mp3 — ffmpeg libmp3lame -b:a 320k
    Given a FLAC with tags and cover art
    When I run mp3 on it
    Then a 320 kbps .mp3 of the same name and duration sits beside it
    And title, artist and cover art are carried over
    And the FLAC's checksum is unchanged

  @runtime-verified
  Scenario: the Finder Quick Actions accept FLAC
    # cite: bin/mp3 — PATH export, needed under Finder's minimal environment
    Given a FLAC
    When either "Convert to 320k MP3" workflow runs on it through automator
    Then it exits 0 and the .mp3 exists

  @runtime-verified
  Scenario: an existing MP3 is not replaced by accident
    # cite: bin/mp3 — the "already exists" check
    Given song.opus and song.mp3
    When I run mp3 song.opus
    Then song.mp3 is left alone and the command exits 1
    And mp3 -f song.opus replaces it

  @runtime-verified
  Scenario: one bad file does not stop the rest
    # cite: bin/mp3 — fail() records the error and the loop continues
    Given a corrupt FLAC among good files
    When I run mp3 on all of them
    Then the good files convert, the bad one is reported, and the exit code is 1
    And no partial .mp3 is left behind
