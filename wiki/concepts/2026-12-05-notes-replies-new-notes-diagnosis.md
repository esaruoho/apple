# 2026-12-05 — why Notes hashtag replies became new notes

**It wasn't the 22:33 notes-dispatch change.** The ledger on the Mini (`~/.local/share/notes-process/ledger.jsonl`) shows every reply from 21:01 to 21:58 as `appended in note` (#rest, #zb, #applefm, Steinmetz question).

From 22:11 on, every reply went to `linked note` because one note title was used three times:

| Note | Created | Title |
|---|---|---|
| 13117 | 22:09:51 | Reactive power characterizes the oscillatory exchange of energy associated… |
| 13123 | 23:52:02 | (same) |
| 13133 | 23:53:04 | (same) |

`bin/notes-process` appends only when `title_count(title) == 1`, because the `notes-process-append 2` Shortcut finds its target note **by title**. When a title is ambiguous it can't tell which note to write into, so it safely creates a `Re: …` linked note instead (p13122, p13128–p13141).

Remedy: delete or retitle two of the three duplicates, or start each question with a different first line.
Possible hardening: have the Shortcut (or an AppleScript path) target the note by id instead of by title.
