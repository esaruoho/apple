---
name: safari
description: Safari tabs and Tab Groups - see, explain and shrink hundreds of open tabs, save AI answers, find power-hungry tabs, search tabs/bookmarks/history. Part of the apple skill.
---
# Safari (part of the apple skill)

Triggers: "too many tabs", "tab groups", "duplicate tabs", "clean up Safari", "which group is that tab in",
"save my AI answers", "Safari is eating battery", "search my history".

| Want | Run |
|---|---|
| See all groups and piles | `bin/tabgroups` |
| Why remove these repeats? | `bin/tabgroups dupes` (which copy stays, last-used dates) |
| Front pages and inboxes | `bin/tabgroups doors` |
| Find one tab | `bin/tabgroups find <words>` |
| Clean-up plan with tick boxes | `bin/tabgroups plan --open` |
| Do chosen lines | `bin/tabgroups apply <numbers> --yes` |
| Add / remove / move one tab | `bin/tabgroups add\|remove\|move … --yes` |
| Bring tabs back | `bin/tabgroups undo N --yes` |
| Save Google AI answers | `bin/tabgroups answers --max N --yes` |
| Power-hungry tabs | `bin/safari-hogs` |
| Step through one site's tabs | `bin/tab-hunt <site>` |
| Bookmarks, history, other devices' tabs | `safari-exporter/` |

## Rules
1. **Looking is free, touching is not.** Reading uses a copy of Safari's database. Anything with `--yes` opens a
   Safari window: run it only when the user has said so for *that kind* of tab, and never while they are watching something.
2. **Give the evidence before asking.** Name the page, the copies, the dates, what stays, what is lost.
3. **Blank address does not mean empty.** Local files have a blank `url`; the real one is `LocalURL`.
4. **Search pages can hold AI answers.** AI Mode conversations are never offered for removal. Ordinary searches often
   carry an AI Overview that will come out different next time: save first.
5. **Save the full tab list, do one, check, then the rest.** Compare before and after by tab id.
6. Say what went wrong as plainly as what worked.

Details: [`wiki/concepts/safari-tabgroups.md`](../wiki/concepts/safari-tabgroups.md) ·
[`safari-tab-power.md`](../wiki/concepts/safari-tab-power.md) · [`safari-export-schema.md`](../wiki/concepts/safari-export-schema.md)
