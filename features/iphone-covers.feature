# Report card: bin/iphone-covers (2027-01-01)
# Session: features/iphone-covers.session.md   Page: wiki/concepts/iphone-music-album-covers.md
Feature: Delete the album covers the iPhone's Music app hoards
  @built @hw-verified
  Scenario: covers can be deleted over the cable
    Given an iPhone 16 Pro with 57,904 cover files (14.6 GB) and 0.8 GB free
    When they were deleted, one as a test and then the rest
    Then the phone refused none and had 15.6 GB free
    # Done by the one-off script this tool was made from, not by bin/iphone-covers itself
  @built @hw-verified
  Scenario: `iphone-covers` counts covers and shows how many belong to nothing in the library
    # bin/iphone-covers scan() and belonging(); run on the phone after the deletion: 0 covers, 56,006 of 57,896 unused
  @built @sim-verified
  Scenario: `delete` without --yes changes nothing
  @built @sim-verified
  Scenario: if the phone refuses the one-cover test, nothing else is touched
  @built @sim-verified
  Scenario: songs, the music list and files with unexpected names are left alone
    # SAFE pattern in bin/iphone-covers; all @sim-verified lines: bin/test-iphone-covers
  @built @untested
  Scenario: `delete --yes` and `--wait` in the finished tool, on a real phone that has covers
  @todo
  Scenario: find out whether the covers come back when Sync Library is turned on again
