---
description: Delete Xcode's leftover Metal Toolchain downloads (~700 MB each) with `bin/metal-purge`; plain `-deleteComponent` misses old builds, `-buildVersion` reaches them.
---

# Metal Toolchain purging

Since Xcode 26 the Metal compiler is a separate download, stored in
`/System/Library/AssetsV2/com_apple_MobileAsset_MetalToolchain/<hash>.asset`. Apple marks it
`NeverCollected`, so each Xcode update can leave the previous one behind.

```bash
metal-purge               # what is installed, and which build Xcode wants now
metal-purge dry-run       # what would go; changes nothing
metal-purge delete all    # or one build: metal-purge delete 17C48
```

- **Never `rm` these.** The folder is SIP-protected. Apple's command needs no sudo.
- **The trap:** `xcodebuild -deleteComponent MetalToolchain` only tries the build the current Xcode wants, and
  fails with `Asset not downloaded for '17C7003j'`. Adding `-buildVersion <old build>` works. The help text lists
  `-buildVersion` only for `-downloadComponent`. Each asset's build is in its `Info.plist`.
- **Who needs it:** only projects that compile `.metal` shaders. To get it back:
  `xcodebuild -downloadComponent MetalToolchain`.

First use, 2026-12-22, Xcode 26.3: removed 17B54 and 17C48, 1.37 GB. Related:
[simulator-runtime-purging](simulator-runtime-purging.md), `bin/disk-valve why`. Step-by-step lesson:
[reclaim-space-from-metal-toolchains](../lessons/reclaim-space-from-metal-toolchains.md).
