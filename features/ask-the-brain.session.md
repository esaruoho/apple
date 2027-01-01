# ask-the-brain: session

## How to get back
- Transcript: file:///Users/esaruoho/.claude/projects/-Users-esaruoho-work-apple/9c51a418-152c-4b9d-91a6-b38a7e822966.jsonl
- Session ID: `9c51a418-152c-4b9d-91a6-b38a7e822966`
- Resume: `claude --resume 9c51a418-152c-4b9d-91a6-b38a7e822966`
- Asked and built 2027-01-01; Shortcut signed 20:04 EET.
- Card: [ask-the-brain.feature](ask-the-brain.feature)

## What was asked
Esa's HomePod mini gave the outside weather for "what's the temperature" and could not say how many people live on Earth.
Then: "can i use claude with homepodmini and get answers back", and "i have a gemini api key. can we just do that".

## What was decided
- The HomePod only listens and speaks; the iPhone runs the Shortcut.
- gemini-3.5-flash-lite: under a second in two of three Mac tests, 3.4 s in the other. Siri may give up on slow answers.
- Gemini's Interactions API, because its request is flat. generateContent needs nested lists.
- The key is asked for on adding and is never in the file. Requests are sent with store: false.

- Later the same evening Esa: "for regular question, we want Apple PCC answer". So Brainbox (`--pcc`) was added: no API key.
  Signed on the Mini, dropped in iCloud Drive/inbox-from-mac for the iPhone. The Gemini version stays as the spare.

## RESULT
- Files: bin/build-ask-the-brain-shortcut.py, this card, wiki/devices/HomePod.md.
- The .shortcut is gitignored; rebuild it with the script.
- Ask the Brain is added to Shortcuts; neither version has been tried on the HomePod yet.
- direct-push, no PR. Commits: `git log -- features/ask-the-brain.feature`.
