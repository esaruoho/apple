---
description: Apple ships its own agent skills inside Xcode 27 (`xcrun agent skills export`). How this repo gets them, where they live, what works outside Xcode, and what does not on macOS 15.
---
# Apple's agent skills from Xcode

Xcode 27 ships guidance that Apple's engineers wrote for coding agents: one folder per topic, each with a
`SKILL.md` and a `references/` folder, in the same open format Claude Code uses. Apple provides a command to
copy them out so other agents can use them. This repo keeps a copy and routes tasks to it.

- Router (what to read for which task): [`xcode/SKILL.md`](../../xcode/SKILL.md), slash `/xcode`.
- Tool: [`bin/xcode-skills`](../../bin/xcode-skills). Tests: `bin/test-xcode-skills`.
- Card: [`features/xcode-skills.feature`](../../features/xcode-skills.feature).

## Getting them

| Situation | Command |
|---|---|
| This Mac has Xcode 27 or later | `bin/xcode-skills export` |
| No Xcode 27 here | `bin/xcode-skills fetch` |
| What is installed and from where | `bin/xcode-skills status` |
| Has the store been edited since? | `bin/xcode-skills verify` |
| Which Xcode tools work on this Mac | `bin/xcode-skills doctor` |

Apple's own command is `xcrun agent skills export --output-dir <absolute path>`. The path must be absolute: a
relative one is resolved against Xcode's working directory and fails. `export` runs it against whichever
`/Applications/Xcode*.app` has the `agent` tool, by setting `DEVELOPER_DIR`, so `xcode-select` is not changed.

`fetch` is for a Mac that cannot run Xcode 27. It takes two unrelated public exports, compares them file by file
(ignoring only the order of frontmatter keys, which differs between Xcode builds), and installs only when they
match. It also refuses any file that pipes into a shell or downloads something. The public copies are
unofficial; matching each other is evidence, not proof. Replace a fetched store with `export` once a Mac with
Xcode 27 is at hand.

## Where they live, and why not in git

`xcode/apple-skills/<name>/`, with `PROVENANCE.json` (source, Xcode build, a SHA-256 per file). The folder is
gitignored: the text is Apple's, carries no licence to redistribute, and this repo is public. The router, the
tool and this page are ours and are committed.

They are deliberately **not** linked into `~/.claude/skills/`. Every skill there adds its description to every
session. One router entry (`/xcode`) costs one line and loads Apple's text only when a task needs it.

## What works outside Xcode

Most of the skills are knowledge: they tell the agent how to write and review code, and work anywhere. Two
call tools that only Xcode's own agent has:

- `device-interaction` (screenshots, UI hierarchy and synthesized touches on a device or simulator);
- `audit-xcode-security-settings` (reads build settings through an Xcode tool).

The router gives the fallback for each. More skills exist inside Xcode than the export writes out (string
catalog translation, Dynamic Type); Xcode injects those by context and they are not in the store.

## Xcode's live tools (MCP)

Since Xcode 26.3, `xcrun mcpbridge` offers Xcode's build, test, preview and documentation-search tools to an
outside agent: `claude mcp add --transport stdio xcode -- xcrun mcpbridge`, with Xcode running and
Settings ▸ Intelligence ▸ "Xcode Tools" on.

**On macOS 15.8.3 with Xcode 26.3 the bridge does not start.** It dies in `dyld` with
`Symbol not found: _$s10AppSandbox17ASBBinaryIdentityC14teamIdentifierSSSgvg`, expected in the system's
`AppSandbox.framework`: the tool was built against a newer macOS. Xcode itself runs; only the bridge fails.
`bin/xcode-skills doctor` reports this per Xcode. Do not add the MCP server on a Mac where it fails: Claude
Code then shows a failed server in every session.

## Versions

The skills describe the Xcode 27 SDKs. With an older Xcode the best-practice skills (`swiftui-specialist`,
`app-intents-specialist`, `modernize-tests`, `xctrace`) are still right. The `-whats-new-27` and Siri skills
describe APIs that an older SDK does not have. Check `xcodebuild -version` before promising a feature.
`xctrace` in Xcode 26.3 has only `record`, `import`, `export`, `remodel`, `symbolicate` and `list`. The
`toc` → `list tracks` → `show` reading flow and `triage --style hangs` that the skill teaches need Xcode 27:
run `xcrun xctrace help` first, as the skill itself says, and on Xcode 26 read a trace with `xctrace export`.

Sources: Apple, "Xcode 26.3 unlocks the power of agentic coding" (newsroom, February 2026);
avanderlee.com, "Using Xcode 27's Agent Skills in Claude, Codex, and Cursor";
petegoldsmith.com, "Xcode 27 ships with agent skills, and you can export them" (June 2026).
