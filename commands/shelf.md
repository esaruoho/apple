---
description: Every file you had open in Sublime Text, newest first. Usage `/shelf [words]` lists; `/shelf open|done <words>`, `/shelf unsaved`, `/shelf trim`.
allowed-tools: Bash
argument-hint: "[words | open <words> | done <words> | unsaved | trim]"
---

If the arguments start with `open`, `done`, `unsaved`, `save` or `trim`, run `/Users/esaruoho/work/apple/bin/shelf $ARGUMENTS`.
Otherwise run `/Users/esaruoho/work/apple/bin/shelf -l $ARGUMENTS | head -40`. Run once with Bash, then stop.
