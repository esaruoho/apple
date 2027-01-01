# iphone-covers: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/7a3b0e8b-524d-4821-a9db-6227a2c937b3.jsonl
- Session ID: `7a3b0e8b-524d-4821-a9db-6227a2c937b3`
- Resume: `claude --resume 7a3b0e8b-524d-4821-a9db-6227a2c937b3`
- Found 2026-12-31 from 20:28, covers deleted 2027-01-01 12:27, tool built from 12:28 EET.
- Card: [iphone-covers.feature](iphone-covers.feature)
- Do not publish the transcript: it holds private tab, photo and message details.

## What was asked
Esa sent a picture of a full iPhone. Told to remove downloaded music, Esa answered: "I have 10 megabytes of music on
this iPhone, but the document says 15 gigabytes. That's not valid." That was right. Later: "Log this skill into Apple
skill to know how to delete the album covers. How is it even possible that Apple stash this many album covers??"

## What went wrong on the way
- The "Music" size was first taken to mean songs. Measuring the folder showed covers.
- Turning off Sync Library was suggested as the fix. It left every cover in place.
- The covers were copied to the Mac first. Esa: "THEY. DO. NOT. MATTER." The copy was deleted.

## RESULT
- Files: bin/iphone-covers, bin/test-iphone-covers, commands/iphone-covers.md, wiki/concepts/iphone-music-album-covers.md,
  skill.md, wiki/log.md.
- direct-push, no PR. Commits: `git log -- features/iphone-covers.feature`.
