# Build notes-process-append — step by step (on the Cloudcity Mac mini)

Goal: a Shortcut that **appends** a reply to an existing note, with **zero dialogs**. Then `#process` answers stay inside the same note.

**The one rule:** no field may say **Ask Each Time** and no field may be empty. Every field must show a **blue pill** (a variable).

## 0. Start clean

1. Open **Shortcuts.app** on the Mac mini.
2. If a Shortcut named **notes-process-append** already exists, right-click it → **Delete**. That is the old generated one that failed.
3. Press **⌘N** for a new Shortcut. Click the title at the top and name it exactly: **notes-process-append**

## 1. Settings: what the Shortcut receives

4. Click the **ⓘ** (Shortcut Details) in the right sidebar.
5. In the editor, the top block says **Receive … input from …**. Click it and set it to receive **Any** input.
6. Where it says **If there's no input:**, choose **Stop and Respond**. Never "Ask For".

## 2. Action 1: read the request

7. In the action search on the right, type **Get Dictionary from** and drag **Get Dictionary from Input** into the editor.
8. Its field must show the blue pill **Shortcut Input**. If not, click the field → **Select Variable** → **Shortcut Input**.

## 3. Action 2: find the note

9. Search **Find Notes** and drag it under action 1.
10. Click **Add Filter**. Set the filter to **Name** · **is**.
11. Click the empty value field of the filter → **Select Variable** → tap the **Dictionary** pill.
12. Tap that **Dictionary** pill again → in **Get Value for Key**, type **title**. The pill now reads **Dictionary › title** (or "title").
13. Turn **Limit** on and set it to **1**.

## 4. Action 3a: make the reply rich text

14. Search **Make Rich Text from Markdown** and drag it under action 2.
15. Click its field → **Select Variable** → tap **Dictionary** → **Get Value for Key** → type **markdown**.

## 5. Action 3b: append it

16. Search **Append to Note** and drag it under action 3a.
17. Its first field (what to append) must show **Rich Text from Markdown**. If not: click → Select Variable → **Rich Text from Markdown**.
18. Its second field (which note) must show **Notes** (the output of Find Notes). If it says "Ask Each Time" or "Choose": click → **Select Variable** → **Notes**.

## 6. Check before saving

19. Read every action top to bottom. **Not one field may say "Ask Each Time", "Choose" or be empty.** Five blue pills: Shortcut Input · title · markdown · Rich Text from Markdown · Notes.
20. Close the editor (it saves by itself).

## 7. Tell Claude "it's in"

Claude then runs the probe test on the Mini: it appends **ok #done** to a throwaway note **append-probe-7731 (safe to delete)**. It must work with **zero dialogs**. Only then is it switched on for `#process`.

## Decision (Esa, 2026-12-05)
- Shortcut built by hand on the Mini; Find Note uses **contains** (kept on purpose).
- `#process` unchanged (reply = linked "Re:" note).
- New tag **`#rest`** = reply APPENDED into the same note via `notes-process-append`
  (second pane: `notes-process --watch 15 --tag '#rest' --shortcut notes-process-append`).
- Blocked until the probe passes: `shortcuts run` from outside returns "Running was cancelled".
