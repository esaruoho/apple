# Report card: bin/shelf + sublime/shelf_plugin.py (2027-01-01)
# Session: features/shelf.session.md   Page: wiki/concepts/sublime-shelf.md
Feature: Sublime Text starts light, and every file that was open stays one key away
  @built @hw-verified
  Scenario: `shelf trim` turns 302 windows into one without losing a file or unsaved text
    # bin/shelf trim(), light(); Sublime then measured 376 MB with 65 tabs
  @built @hw-verified
  Scenario: a file opened with `open` becomes a tab in the same window and is logged to the shelf
    # sublime/shelf_plugin.py log(); setting written by bin/shelf install()
  @built @sim-verified
  Scenario: above the limit, the clean tab unused longest is closed; unsaved, untitled, missing and loading tabs are not
    # sublime/shelf_plugin.py enforce_cap(); bin/test-shelf with a stand-in for Sublime
  @built @sim-verified
  Scenario: saving twice adds nothing, and a file marked done stays off until it is opened again
    # bin/shelf save(), load(); bin/test-shelf
  @built @hw-verified
  Scenario: `shelf` shows the list and the file side by side in Terminal.app
    # bin/shelf browse(); screenshot checked, keys driven in a headless terminal
  @built @untested
  Scenario: `shelf` in iTerm2
