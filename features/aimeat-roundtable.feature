# WHAT THIS CARD SPAWNS:
# codespace: roundtable/bridge.py, roundtable/install.py, bin/aimeat-roundtable, test_aimeat_roundtable.py
# thinkspace: aimeat-roundtable.session.md and bundled transcript
# areaspace: OWNS text intake and results; reuses Convey's panel and MLX.
# MUST NOT TOUCH existing papers, dossiers, other queued work or persona corpora.
# SESSION: aimeat-roundtable.session.md
# RESULT: Feature/card e269dfc8, direct-push to main, no PR. Deployed on CloudcityMacMini.
# RESULT: Delivery record and compatibility seed are recorded by this card's git history.
# WATCH: stream_section verify_panel candidates collect prepare_roster FM_MLX_NO_SSH
# RESULT-LOG >>
#   2027-01-02  direct-commit  touched: collect
#   2027-01-01  direct-commit  touched: candidates
#   2027-01-01  direct-commit  touched: collect
#   2026-12-28  direct-commit  touched: collect
#   2026-12-26  direct-commit  touched: collect
#   2026-12-26  direct-commit  touched: collect
#   2026-12-26  direct-commit  touched: collect
#   2026-12-25  direct-commit  touched: collect
#   2026-12-21  direct-merge  merge 5c3a4162  touched: collect
#   2026-12-19  direct-commit  touched: collect
#   2026-12-16  direct-commit  touched: collect
#   2026-12-14  direct-commit  touched: candidates
#   2026-12-14  direct-commit  touched: candidates
#   2026-12-12  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-11  direct-commit  touched: collect
#   2026-12-09  direct-commit  touched: collect
#   2026-12-06  direct-commit  touched: candidates
#   2026-11-26  direct-commit  touched: candidates
#   2026-11-24  direct-commit  touched: collect
#   2026-11-24  direct-commit  touched: collect
#   2026-11-19  direct-commit  touched: collect
#   2026-11-19  direct-commit  touched: collect
#   2026-11-15  direct-commit  touched: candidates
#   2026-11-13  direct-commit  touched: candidates collect
#   2026-11-13  direct-commit  touched: collect
#   2026-11-11  direct-commit  touched: collect
#   2026-11-10  direct-commit  touched: candidates
#   2026-11-10  direct-commit  touched: candidates collect
#   2026-11-08  direct-commit  touched: FM_MLX_NO_SSH
#   2026-11-08  direct-commit  touched: collect
#   2026-11-08  direct-commit  touched: collect
#   2026-11-01  direct-commit  touched: collect
#   2026-10-23  direct-commit  touched: collect
#   2026-10-21  built and deployed via Syncthing; 18 behavioral tests and two 18-turn Mini jobs verified

Feature: A text file in the AIMEAT folder receives a grounded MLX roundtable beside it
  As Esa I want one text-file drop to start the existing panel automatically
  So that its Bearden and Prigogine readings return to the work without manual dispatch.

  @runtime-verified
  Scenario: New stable text file starts the Sages panel and streams saved turns
    # cite: roundtable/bridge.py main process stream_section render
    Given Cloudcity-Boot runs the intake against the synced AIMEAT folder
    When a UTF-8 text file finishes arriving
    Then every seat in the Mini's full bench discusses it through the existing Convey MLX roundtable
    And Rigel and the other generalist voices join the grounded historical voices
    And a roundtable Markdown result and JSON status appear beside the source

  @code-verified @runtime-untested
  Scenario: The whole document is assigned explicit source sections
    # cite: roundtable/bridge.py sections process
    Given source text exceeds one panel context
    When the document is processed
    Then every source character belongs to a recorded section
    And completion requires the requested turns and all selected seats in every section

  @code-verified @runtime-untested
  Scenario: Restart and source revision preserve provenance
    # cite: roundtable/bridge.py job_for process render
    Given an interrupted document has completed sections
    When intake resumes
    Then completed sections are skipped
    And completed documents are not regenerated on each poll
    And changed source bytes receive a new archived job

  @code-verified @runtime-untested
  Scenario: A failed local MLX endpoint cannot start an SSH retry
    # cite: bin/fm-mlx FM_MLX_NO_SSH ; roundtable/bridge.py stream_section
    Given the Mini's local MLX endpoint is unavailable
    When a bounded roundtable job runs
    Then its failure is saved for bounded retry
    And the bridge disables SSH fallback and kills timed-out subprocess groups

  @stock
  Scenario: Existing extracted sidecars are not submitted automatically
    # cite: roundtable/bridge.py candidates
    Given existing PDF text sidecars and roundtable results in the AIMEAT folder
    When the watcher scans
    Then generated sidecars and results are excluded
    And source documents remain unchanged

  @runtime-verified
  Scenario: The laptop cannot execute the inference worker
    # cite: roundtable/bridge.py require_mini verify_panel main ; roundtable/install.py install
    Given the current host is RayMac rather than CloudcityMacMini
    When the worker or remote installer is invoked
    Then it refuses before loading the model or compiling the Mini's Boot app

  @runtime-verified
  Scenario: Folded persona instructions survive the dependency-free roster reader
    # cite: roundtable/bridge.py fold_roster prepare_roster verify_panel
    Given Sages contains multiline Prigogine and Hilarion instructions
    When the Mini prepares its derived AIMEAT roster
    Then those instructions are prose rather than literal YAML fold markers
    And the original Sages roster is unchanged

  @runtime-verified
  Scenario: The whole bench is discovered instead of hardcoding a subset
    # cite: roundtable/bridge.py prepare_roster process main ; test_aimeat_roundtable.py test_full_installed_bench_gets_two_turns_per_person_including_rigel
    Given the Mini declares its full bench in all.yaml or in Sages plus Classic
    When a new file arrives without seat overrides
    Then every distinct declared participant is seated
    And two full panel rounds are requested for every source section

  @runtime-verified
  Scenario: Generated results return through comms without changing the archive share
    # cite: roundtable/bridge.py render collect ; bin/tag-watcher main
    Given the archive share is send-only on the originating computer
    When the Mini streams a discussion
    Then it publishes hash-linked Markdown and status through the two-way comms share
    And the existing local watcher files only matching source revisions
    And collection performs no model inference

  @code-verified @runtime-untested
  Scenario: A clean older Convey checkout can reproduce the grounded panel upgrade
    # cite: roundtable/install.py compatible_function ; roundtable/convey-roundtable.py.txt
    Given the checkout lacks named-seat and per-persona lore support
    When deployment prepares the roundtable function
    Then it uses the bundled snapshot already verified on the Mini
    And structured error reporting is not duplicated on repeated preparation
