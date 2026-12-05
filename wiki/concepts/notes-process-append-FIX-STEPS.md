# Fix "notes-process-append 2" — so it never shows the note list

The list appears because **Append** does not get the note from **Find Notes**. Do these in Shortcuts.app, top to bottom.

## A. Remove the wrong action
1. Find the row **Open Note**. Click the **⊗** at its right end. It disappears.

## B. Put Find Notes back
2. In the search field on the right, type **Find Notes**.
3. Drag **Find Notes** into the editor, **under "Get Value for title"** and **above "Get Value for markdown"**.
4. In it, click **Add Filter**. Make the filter read: **Name** · **contains**.
5. Click the empty value field of the filter → **Select Variable** → click the **Dictionary Value** pill that sits under **"Get Value for title"**.
6. Tick **Limit**, set **Get** to **1**.

## C. Connect Append to the found note
7. Go to the last row: **Append … to Note**.
8. Click the word **Note** at its end. If it shows a 💬 bubble or "Ask Each Time": choose **Clear**.
9. Click the empty field again → **Select Variable** → click the **Notes** pill (yellow Notes icon) that sits under **Find Notes**.
10. The row must now read: **Append** [Rich Text from Markdown] **to** [🟨 Notes]. No 💬 anywhere.

## D. Test (in iTerm on this Mac)
11. Paste:   shortcuts run "notes-process-append 2" -i /tmp/p.json; echo "exit=$?"
12. **No list should appear.** Then save this file (⌘S) — Claude sees the save and checks the probe note for **ok #done**.

If anything looks different from these words: paste a screenshot of the whole Shortcut here and save.
