# Report card: bin/metal-purge (2026-12-22). Session: features/disk-valve.session.md
Feature: Remove leftover Xcode Metal Toolchains safely
  @built @hw-verified
  Scenario: `xcodebuild -deleteComponent MetalToolchain -buildVersion <build>` removed 17B54 and 17C48 without sudo
  @built @sim-verified
  Scenario: the script's dry-run changes nothing; delete needs a target, reports failures, removes one or all (`metal-purge test`)
  @untested
  Scenario: the script itself deleting a real toolchain (both were already removed by hand with the same command)
