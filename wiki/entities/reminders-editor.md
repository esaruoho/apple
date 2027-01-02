---
description: reminders-editor creates and completes Apple Reminders from the command line, in any list, in under a second; the same program as reminders-exporter. Commands, how it was tested, and the traps.
---
# reminders-editor

Create, complete and export Apple Reminders from a terminal, a script or a hardware button.
Code: [`reminders-exporter/`](../../reminders-exporter/README.md). Card: [`features/exporter-writes.feature`](../../features/exporter-writes.feature).

**Two names, one program.** It began as `reminders-exporter`, which only wrote reminders out as Markdown. Since
2027-01-02 it also changes them, so use `reminders-editor` for that. The old name keeps working: Hey Sal, the grand
export and a Loupedeck button call it.

## Create

```bash
reminders-editor create "Call dentist"                                # the default list
reminders-editor create "Call dentist" --list Teot                    # a list you name
reminders-editor create "Call dentist" --due "2027-01-15 10:00"       # a time also sets an alert
reminders-editor create "Pay rent" --due tomorrow                     # all day; also today, +3d
reminders-editor create "Call dentist" --body "Bring card" --priority high
```

`--dry-run` changes nothing. `--json` prints the new id. The list must exist already: a wrong name prints the
lists there are and creates nothing. It does not make new lists. In a shared list, the others see the change too.

## Complete

```bash
reminders-editor complete dentist              # part of the title
reminders-editor complete dentist --list Teot  # only in that list
reminders-editor complete 065C197B             # the id, or its first 8 characters
reminders-editor complete dentist --undo       # open it again
```

It must match exactly one. If several match, they are listed with their ids and nothing changes.

## List and export

```bash
reminders-editor lists                         # every list with its count; slow, about 40 seconds
reminders-editor export --lists Teot           # a list as Markdown files
```

## Tests

- `bin/test-exporter-writes`: dates, and picking the right reminder. It creates nothing.
- Live, 2027-01-02: created in a named list with a due time, completed, reopened, read back from the Reminders
  database, then removed. 0.2 to 0.7 s per change.
- Not tried: `--flagged` in its present form, and Hey Sal's "remind me to" by voice.

## How it works, and the traps

- **Looking up** reads the Reminders database, read-only. The terminal needs Full Disk Access.
- **Changing** goes through EventKit, called from JavaScript for Automation, so nothing is compiled.
- **AppleScript is the fallback** when the terminal has no Reminders permission, and for `--flagged`, which EventKit
  cannot set. On a large library it took 75 to 86 s to complete one reminder.
- **A due time needs a timezone.** Without `timeZone` on the date, 10:00 was stored as a floating time and read back as 12:00.
- **Never paste a title into AppleScript source.** Titles go in as arguments, so quotes in them are harmless.
