---
description: Hub — "Apple Could Do It": undeveloped seed ideas that Apple, as a company, could ship using hardware and frameworks it already owns. One subpage per idea.
---

# Apple Could Do It

Ideas that **Apple, as a company, could ship**, often almost entirely from parts it already has (Continuity, Handoff, UWB, Vision, the Neural Engine, Shortcuts, the window server). Each subpage leads with *why Apple could do it*, then how we could approximate it ourselves today, then the open risk and the first experiment.

This continues the role this repo carries on: the Product Manager of Automation Technologies that Apple eliminated in 2016. Spotting what Apple *could* do is part of the job.

## Status legend
🌱 seed (logged, nothing built) · 🧪 spike (an experiment exists) · 🔧 built (our version works) · 🍎 Apple shipped it

## Ideas
| Idea | Status | One line |
|---|---|---|
| [Shake-to-Window ("Fling")](shake-to-window.md) | 🌱 seed | Shake/point the iPhone at a Mac window → the phone's text/document lands there and starts. |
| [Show the Book](show-the-book.md) | 🧪 spike (`bin/bookscan`) | iPhone on a stand watches you turn pages → auto-capture → live OCR → a searchable PDF that grows on the Mac. No 25-page cap. |

## Adding an idea
New file `wiki/apple-could-do-it/<slug>.md` with `status:` frontmatter, sections in this order: **Apple could do it** → **How we could do it today** → **The one real unknown** → **Related**. Then add a row above. The index regenerates on commit.
