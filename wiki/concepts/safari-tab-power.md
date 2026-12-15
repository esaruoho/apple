---
description: Finding the power-hungry Safari tab — PID↔tab fingerprinting, why background tabs must not be JS-probed, bin/safari-hogs.
---
# Safari tab power: which tab is the hog?

Tool: [`bin/safari-hogs`](../../bin/safari-hogs) · slash `/safari-hogs` · card `features/safari-hogs.feature`.

## What macOS gives you (probed 2026-11-10, Safari 26 / WebKit 20624)
- Every Safari tab group runs in a `com.apple.WebKit.WebContent` XPC process under
  `/System/Volumes/Preboot/Cryptexes/App/.../StagedFrameworks/Safari/...`. Mail and Keyboard Maestro
  have their own WebContent processes under `/System/Library/Frameworks/WebKit...`, so filter on the **Safari path**.
- `lsappinfo` names them only "Safari Web Content" / "(Cached)". **Service workers do carry the
  domain**: "Safari Service Worker (youtube.com)". There is **no public PID→tab URL API**. Activity Monitor uses private SPI.
- Processes do not map 1:1 to tabs: 568 tabs ran in ~13 WebContent processes. Sleeping tabs have no live process.
- `top -stats pid,cpu,power` gives an energy column per PID.

## The fingerprint trick (PID ↔ tab)
`do JavaScript` a 400 ms busy loop in one tab and watch which WebContent PID's cumulative CPU
(`ps -o time`) jumps. That PID hosts the tab. It needs Safari ▸ Develop ▸ *Allow JavaScript from Apple Events* (already on).

## 🔴 Trap: never JS-probe background tabs
`do JavaScript` on a tab Safari has put to sleep **reloads it**. A Google Sheet tab reported `performance` age **0 s**
right after the probe. With hundreds of tabs, a full sweep would itself become the power hog.
So only each window's **current tab** gets probed. A hot PID with no front tab is reported as
"background tab(s) in pid N". The tool doesn't guess at them.

## AppleScript gotcha
Inside `tell application "Safari"`, the word `tab` means Safari's **tab class**, not the tab character.
`i & tab & …` silently produced an empty result. Use `character id 9`.

## Per-tab metrics
Media playing (the classic battery drain), DOM node count, iframes, bytes fetched and page age.
Process power and CPU belong to the **process**, which can be shared by several tabs.

## Background tabs without waking them (added same day)
Each WebContent process mmaps WebKit network-cache bodies (`…/WebKitCache/Version 17/Records/<partition>/Resource/<hash>-blob`).
The sibling record file (same path without `-blob`) starts with the **partition string**, which is the top-level site (e.g. `google.com`).
So `lsof -Fn -p PID` → records → sites tells you which sites a process is serving. Tabs whose site matches become candidates.
Limit: every tab of that site matches, sleeping ones included, so this gives site-level precision, not tab-level.
**`worst` never guesses (rewritten 2026-12-15).** The old version scored tabs by their *process's*
power, so every tab on a busy site tied, and the "walk down the list" jumped to whichever came first
— a tab untouched for weeks. Now: if no page process is above 5% CPU it says "Nothing is hogging"
and touches nothing; if the hog is one of N same-site tabs it **lists** them (current tabs first) and
does not jump; it only brings a tab forward when the match is exact (fingerprint) or unique. The
report leads with a **By site** rollup (summed CPU, process count, tab count, repeated titles), because
one site can run many processes — e.g. 8 `annas-archive.gl` processes at 72% CPU, 10 tabs stuck on
"DDoS-Guard" challenge pages. Also fixed: WebKit opens cache bodies as `Blobs/<sha1>`, a hard link
to `Records/…-blob`; both are now resolved (by inode), so busy processes stop showing as unmatched.
