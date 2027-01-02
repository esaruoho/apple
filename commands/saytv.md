---
description: Say a word, the Mac and the Apple TV draw it. No argument = open SayTV on the Mac; --help = all commands; go = put SayTV on the Apple TV over AirPlay; off; send words; switch language.
allowed-tools: Bash
argument-hint: --help | go | off | tvs | draw <what> | lang fi|en | state | status | log | <words>
---

Run the apple-skill `saytv` tool on `$ARGUMENTS` (no arguments: opens SayTV.app on the Mac; `--help` shows usage).

```
/Users/esaruoho/work/apple/bin/saytv $ARGUMENTS
```
