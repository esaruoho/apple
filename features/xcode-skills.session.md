# xcode-skills: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/b9521394-91e4-4f8b-bb6a-886e109f5ef4.jsonl
- Session ID: `b9521394-91e4-4f8b-bb6a-886e109f5ef4`
- Resume: `claude --resume b9521394-91e4-4f8b-bb6a-886e109f5ef4`
- Built 2026-12-28, about 12:50 to 13:15 EET.
- Card: [xcode-skills.feature](xcode-skills.feature)

## What was asked
Esa: "boot up apple skill. add, to the apple skill, the subskills that apple makes available aka xcode skills.
all the works required. so that we have a walking apple xcode skill that can code really native apple stuff."

## What was found
- Apple ships agent skills inside Xcode 27 and a command to copy them out: `xcrun agent skills export`.
- This laptop has Xcode 26.3 on macOS 15.8.3. It has no `agent` tool, and its `xcrun mcpbridge` crashes at
  launch (`Symbol not found … AppSandbox`), so Xcode's live MCP tools are not available here either.
- The Mini (asked through the file bridge) runs macOS 27.0 with Xcode-beta 27.0 (27A5209h), which has `agent`.
- Apple's export command, run on the Mini through the bridge with Xcode closed, did not return in 10 minutes
  and wrote no files. Not tried with Xcode-beta open. So the installed copy is the public one, not first-party.
- Two unrelated public repos carry the Xcode 27.3 (27C47) export. They match file for file; the one difference
  is the order of two frontmatter keys in one file.
- A scan of the export for downloads, `sudo`, pipes into a shell and injection phrases found nothing. The first
  version of the scan stopped on a Markdown table column named "Shape"; fixed and added to the test.
- `xctrace` in Xcode 26.3 lacks the `toc` / `show` / `triage` commands that Apple's xctrace skill teaches.

## Decisions
- Apple's text stays out of git (public repo, no licence): `xcode/apple-skills/` is gitignored.
- One router skill (`xcode/SKILL.md`, slash `/xcode`) instead of linking every Apple skill into
  `~/.claude/skills/`, so sessions carry one extra description, not one per Apple skill.
- The Xcode MCP server was not added to Claude Code: it would fail to start on this Mac.

## RESULT
- Files: bin/xcode-skills, bin/test-xcode-skills, xcode/SKILL.md, commands/xcode.md,
  wiki/concepts/xcode-agent-skills.md, skill.md, .gitignore, features/xcode-skills.feature, this file.
- Outside git: xcode/apple-skills/ (the installed skills + PROVENANCE.json); the symlink
  ~/.claude/commands/xcode.md.
- direct-push, no PR. Commits: `git log -- features/xcode-skills.feature`.
