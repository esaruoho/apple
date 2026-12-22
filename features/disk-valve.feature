# Report card: bin/disk-valve + convey download floor + convey-packs sync limits (2026-12-22)
# Session: features/disk-valve.session.md
Feature: Safety valve: "get all the balkanov videos" cannot fill the laptop
  @built @hw-verified
  Scenario: doug-konzen/clips lives on the Mini only
    Given all 7,174 clips were matched by size on the Mini's disk
    When the rule was added to the laptop's convey-packs/.stignore and the local clips were deleted
    Then Syncthing marks every local clip "ignored" and the shared copy is not deleted
  @built @untested
  Scenario: a NEW pack's clips stay on the Mini (last rule /*/clips in .stignore; existing packs are listed with "!")
  @built @untested
  Scenario: Syncthing stops pulling convey-packs below 80 GB free; comms keeps its 1% limit
  @built @sim-verified
  Scenario: convey refuses a video download when the destination disk is low (60 GB on RayMac, 20 GB elsewhere)
    # convey/convey/actions/ytdlp.py refuse_if_disk_low, called by videolib.resolve_video; convey/tests/test_disk_floor.py
  @built @hw-verified
  Scenario: free space is logged every 5 minutes by LaunchAgent com.esaruoho.disk-valve
  @built @sim-verified
  Scenario: alert below 100 GB, below 60 GB (also iPhone), or when 40 GB vanish in 24 h; repeats at most daily
  @built @hw-verified
  Scenario: `disk-valve why` shows the last result at once, a live count while measuring, then what grew
  @todo
  Scenario: merlib-dump and existing packs' clips have no limit of their own; only the alerts cover them
