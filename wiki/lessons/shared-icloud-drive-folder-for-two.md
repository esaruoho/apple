---
description: Apple-native walkthrough for a shared iCloud Drive folder (owner Mac → spouse), including how she finds it on Mac/iPhone.
---
# Shared iCloud Drive folder for two people

The problem: one person keeps asking where specific images are. The fix is one iCloud Drive folder that you own and share with her. It shows up in her Finder and in her Files app, and it stays in sync.

## 1. Create the folder (your Mac)
1. Finder → sidebar **iCloud Drive** (if it's missing, turn it on in Finder ▸ Settings ▸ Sidebar).
2. ⇧⌘N → name it clearly, e.g. **`Family Images`**.
3. Optional structure: `Family Images/2026/`, `…/Kids/`, `…/Documents-as-photos/`. Keep it shallow.

## 2. Share it to her
1. Right-click the folder → **Share…** → choose **Collaborate** (not "Send Copy").
2. Under the collaborate options set:
   - **Who can access:** *Only invited people*
   - **Permission:** *Can make changes* (so she can add images too), or *View only*
   - **Allow others to invite:** off
3. Pick **Messages** or **Mail** and send it to her Apple Account address or number.
   - Alternative: System Settings ▸ Apple Account ▸ iCloud ▸ iCloud Drive ▸ Shared Folders (or Finder ▸ right-click ▸ **Manage Shared Folder…** later on).

## 3. She accepts
- She taps the link in Messages/Mail → **Open**. The folder is added to **her** iCloud Drive.
- Her Mac: Finder → **iCloud Drive**, or the **Shared** item in the sidebar. The folder shows a people/"shared by Esa" badge.
- Her iPhone/iPad: **Files** app → **Browse → iCloud Drive → Family Images**, or the **Shared** section.

## 4. Make it findable (the actual fix for "I can't find it")
- **Mac:** drag the folder into the Finder sidebar **Favorites**.
- **iPhone:** in Files, long-press the folder → **Favorite**. It then sits at the top of Browse.
- **Optional:** add a **Dock** stack on her Mac (drag the folder to the right side of the Dock).
- **Agree on one rule together:** "any image the other might need goes in Family Images, and the file name says what it is" (e.g. `2026-12-passport-scan.jpg`). Spotlight (⌘Space) and Files search then find it by name.

## 5. Putting images in
- **From Photos:** drag the photo onto the folder in Finder (that exports a copy), or on iPhone use Share ▸ **Save to Files** ▸ Family Images.
- **Screenshots/scans:** save straight into the folder.

## Things to know
- The storage counts against the **owner's** iCloud quota (yours), not hers.
- If she deletes a file, it's deleted for both of you. Recover it from iCloud.com ▸ Drive ▸ **Recently Deleted** (30 days).
- If "Optimize Mac Storage" is on, files may show a cloud icon. Opening one downloads it, so that's normal.
- Stop sharing: right-click → Share → Manage Shared Folder → **Stop Sharing**.

## Moving existing files INTO the shared folder shows "Uploading" (verified 2026-12-03)
Moving files into a shared folder is **not** an instant rename: the shared folder is its own iCloud share space (the folder gets a kMDItemCollaborationIdentifier, role Owner), so each item is added to the share on the server. That happens even for files that are cloud-only on this Mac ("dataless" under Optimize Mac Storage). Check with
brctl status com.apple.CloudDocs | grep -F -c needs-sync-up  (0 means done). Real case: 1,203 files / 12 folders moved from <a folder>, about 8 minutes, no errors.
