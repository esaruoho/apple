# Report card: session cards no longer slow down commits (2027-01-01)
# Session: features/session-cards-fast.session.md
# Innards: features/gen-sessions.py (scan, feature_names, load_memo, save_memo), features/test_gen_sessions.py
Feature: Rebuilding the session list costs almost nothing per commit

  @built @sim-verified
  Scenario: only new transcript text is read
    Given ~/.cache/report-card/ remembers where each transcript was last read to
    When a commit touches a card
    Then gen-sessions.py reads only the lines added since then
    And 50 transcripts (1.1 GB) took 5.9 s on the first run and 0.03 s on the second
    # cite: features/gen-sessions.py scan

  @built @sim-verified
  Scenario: the answers are the same as before
    # 46 transcripts compared old against new: 0 different. The other files were in use and not compared.
    # cite: features/gen-sessions.py feature_names (linear replacement for a quadratic regex)

  @built @sim-verified
  Scenario: half-written, shortened or rewritten transcripts and a damaged memory file are handled
    # cite: features/test_gen_sessions.py

  @designed
  Scenario: this stays on the laptop and is not a GitHub Action
    # The transcripts are private and machine-local; esaruoho/apple is public.
