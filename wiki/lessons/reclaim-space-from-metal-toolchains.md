---
description: "Lesson: find and remove the old Metal Toolchains Xcode leaves on your Mac (~700 MB each), by hand with Apple's command or with this repo's `metal-purge`."
---

# Get your disk space back from old Metal Toolchains

If you have used Xcode 26 or later, your Mac may be holding compilers that nothing uses any more. Each is about
700 MB. On the Mac where this was worked out there were two, 1.4 GB together, and the installed Xcode used neither.

## What they are

Metal is Apple's graphics language. Since Xcode 26 its compiler, the Metal Toolchain, is a separate download.
Each Xcode version wants a particular build of it. Apple marks the download `NeverCollected`, meaning macOS
won't clean it up for you, so old ones can stay behind when Xcode updates.

You need one only if you compile `.metal` shader files yourself. Games and apps you just run don't need it.

## 1. Look

```bash
du -sh /System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain/*.asset
```

"No such file or directory" or "No matches found" means there is nothing to remove. Otherwise, get each build number:

```bash
for a in /System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain/*.asset; do
  /usr/libexec/PlistBuddy -c 'Print :MobileAssetProperties:Build' "$a/Info.plist"
done
```

You get something like `17B54` and `17C48`. Then see which build your Xcode wants now:

```bash
xcodebuild -showComponent MetalToolchain
```

## 2. Don't delete the folders yourself

They are inside `/System`, which macOS protects (System Integrity Protection). There is no need to turn that off:
Apple's own command does the job, without an admin password.

## 3. The command, and its trap

The obvious command is this:

```bash
xcodebuild -deleteComponent MetalToolchain
```

It only tries the build your *current* Xcode wants. If what you have is older, it fails:

```
xcodebuild: error: Asset not downloaded for '17C7003j'
```

Name the old build and it works. Xcode's help mentions `-buildVersion` only for downloading, but deleting
accepts it too (tested with Xcode 26.3):

```bash
xcodebuild -deleteComponent MetalToolchain -buildVersion 17B54
```

```
Removed: 17B54.
```

## 4. Or let the script do it

[`bin/metal-purge`](../../bin/metal-purge) in this repo does those steps for you:

```bash
git clone https://github.com/esaruoho/apple.git
cd apple
bin/metal-purge               # what is installed, and what Xcode wants
bin/metal-purge dry-run       # what would be deleted; changes nothing
bin/metal-purge delete 17B54  # one build
bin/metal-purge delete all    # every build, including one your Xcode uses
```

It checks that each toolchain is really gone, and says so if one isn't. `bin/metal-purge test` runs its tests
on a fake folder.

## Changed your mind?

```bash
xcodebuild -downloadComponent MetalToolchain
```

## The idea worth keeping

When a file in `/System/Library/AssetsV2` is eating your disk, look for the Apple tool that put it there and ask
that tool to remove it. Simulator runtimes work the same way:
[simulator-runtime-purging](../concepts/simulator-runtime-purging.md).

Short reference: [metal-toolchain-purging](../concepts/metal-toolchain-purging.md).
