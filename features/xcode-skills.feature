# Report card: Apple's own agent skills (from Xcode 27) as a subskill of the apple skill (2026-12-28)
# Session: features/xcode-skills.session.md
# Innards: bin/xcode-skills, bin/test-xcode-skills, xcode/SKILL.md, commands/xcode.md,
#          wiki/concepts/xcode-agent-skills.md, skill.md (Boot Protocol paragraph), .gitignore
Feature: The apple skill can write native Apple code from Apple's own guidance

  @built @hw-verified
  Scenario: `xcode-skills fetch` installs Apple's skills on a Mac without Xcode 27
    Given this Mac has Xcode 26.3 on macOS 15.8.3 and no `xcrun agent`
    When `bin/xcode-skills fetch` clones two unrelated public exports of Xcode 27.3 (27C47)
    Then it installs into xcode/apple-skills/ only because both match file for file
    And `bin/xcode-skills verify` re-hashes every file against PROVENANCE.json
    # bin/xcode-skills cmd_fetch, compare_trees, install, cmd_verify

  @built @sim-verified
  Scenario: the cross-check ignores frontmatter key order and nothing else
    # bin/xcode-skills canonical + compare_trees; bin/test-xcode-skills (changed reference, extra file)

  @built @sim-verified
  Scenario: a file that downloads something or pipes into a shell stops the install
    # bin/xcode-skills risky_hits; test covers the "| Shape" table column that first tripped it

  @built @untested
  Scenario: `xcode-skills export` takes the skills straight from a local Xcode 27
    # bin/xcode-skills cmd_export: DEVELOPER_DIR + `xcrun agent skills export --output-dir <absolute>`
    # Only the "no Xcode 27 here" branch has run. The Mini has Xcode 27.0 beta with the `agent` tool.
    # 2026-12-28: Apple's command, run on the Mini through the file bridge with Xcode closed, never returned
    # ("running…" for 10 minutes, no files). Untried: the same with Xcode-beta open.

  @built @hw-verified
  Scenario: Apple's text never reaches the public repo
    Given xcode/apple-skills/ is in .gitignore
    Then `git status` shows nothing under xcode/ except SKILL.md
    # .gitignore; the store is deliberately not linked into ~/.claude/skills

  @built @hw-verified
  Scenario: `/xcode` is a skill Claude Code lists, and the apple skill routes Swift work to it
    # commands/xcode.md -> ~/.claude/commands/xcode.md; skill.md Boot Protocol; xcode/SKILL.md table

  @built @hw-verified
  Scenario: `xcode-skills doctor` says which Xcode tools work on this Mac
    Then on macOS 15.8.3 + Xcode 26.3 it reports that `xcrun mcpbridge` does not start (missing system symbol)
    # bin/xcode-skills cmd_doctor

  @designed @untested
  Scenario: a native app is written by reading the routed Apple skill first
    # xcode/SKILL.md "Before writing any Swift". No app has been built through the router yet.

  @todo
  Scenario: Xcode's live tools (build, tests, previews, documentation search) over `xcrun mcpbridge`
    # Blocked on this Mac by macOS 15. Possible on the Mini (macOS 27, Xcode 27 beta): not set up.

  @todo
  Scenario: device-interaction's touch tools outside Xcode's own agent
    # The tools exist only inside Xcode 27's agent. xcode/SKILL.md gives the simctl/devicectl fallback.
