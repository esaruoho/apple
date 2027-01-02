# exporter-writes: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/741af948-6900-4eaa-836a-a56b45227110.jsonl
- Session ID: `741af948-6900-4eaa-836a-a56b45227110`
- Resume: `claude --resume 741af948-6900-4eaa-836a-a56b45227110`
- 2027-01-02. Card: [exporter-writes.feature](exporter-writes.feature)

## What was asked
Esa: "do the reminders + stickies write actions" (from the action queue in TODO.md).

## What was found
- Reminders' AppleScript needed 75 to 86 s to complete one reminder; EventKit needs 0.2 s.
- EventKit stores a due time without a timezone unless one is set; 10:00 then read back as 12:00.
- Stickies keeps colour and position in `.SavedStickiesState`; our notes said it did not.

## RESULT
- Files: reminders-exporter/, stickies-exporter/, bin/hey-sal, bin/test-exporter-writes, wiki/concepts/bulk-exporters.md,
  dictionaries/stickies/stickies-extraction-research.md, TODO.md. Direct push, no PR.

## 2027-01-02, later: the name
- Esa: "if it's creating, why is it a reminders-exporter? instead of reminders-editor".
- Built: `reminders-editor` as a second name; wiki page `wiki/entities/reminders-editor.md`. Tested live under that name.
