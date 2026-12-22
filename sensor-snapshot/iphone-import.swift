// iphone-import — pull a full-resolution photo off a USB-tethered iPhone via
// ImageCaptureCore (PTP). Apple-native; no third-party deps.
//
// Unlike Continuity Camera (Path 1, capped ~2MP), this transfers the ACTUAL
// file the iPhone's Camera.app wrote — 12MP, 48MP ProRAW, HEIC, whatever — so
// the trigger is your finger on the shutter and the Mac copies the result.
//
//   iphone-import --latest <destdir>   download the newest photo on the phone now
//   iphone-import --watch  <destdir>   wait for the NEXT new photo, import it, exit
//   iphone-import --list               list the camera devices ImageCaptureCore sees
//
// Needs: iPhone tethered + unlocked + "Trust This Computer". The session-open is
// retried for ~80s so you can unlock the phone AFTER starting. In --watch the
// next photo is found by POLLING (close→reopen re-enumerates) every 2s, because
// ImageCaptureCore's didAdd push event is unreliable for iPhone captures.

import Foundation
import ImageCaptureCore

let args = Array(CommandLine.arguments.dropFirst())
func err(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

let listOnly = args.contains("--list")
let watch = args.contains("--watch")
let latest = args.contains("--latest")
let nameOnly = args.contains("--name-only")   // --latest: print newest name, no download
let watchInitial = args.contains("--initial")   // --watch: also grab current newest first
let since: Date? = args.firstIndex(of: "--since").flatMap { i in i+1 < args.count ? Double(args[i+1]).map { Date(timeIntervalSince1970: $0) } : nil }
func isPhoto(_ f: ICCameraFile) -> Bool {
    let n = (f.name ?? "").lowercased()
    return n.hasSuffix(".jpg") || n.hasSuffix(".jpeg") || n.hasSuffix(".heic") || n.hasSuffix(".png") || n.hasSuffix(".dng")
}
let destDir = args.last.flatMap { $0.hasPrefix("--") ? nil : $0 }

guard listOnly || ((watch || latest) && destDir != nil) else {
    err("usage: iphone-import (--latest|--watch) <destdir> | --list"); exit(1)
}

final class Importer: NSObject, ICDeviceBrowserDelegate, ICCameraDeviceDelegate, ICCameraDeviceDownloadDelegate {
    let browser = ICDeviceBrowser()
    var camera: ICCameraDevice?
    var baseline = Set<String>()      // item names present when --watch started
    var done = false
    var exitCode: Int32 = 0
    var unlockTries = 0
    let maxUnlockTries = 40           // ~80s of retrying (2s tick) while you unlock
    var sessionOpen = false
    var wantRetry = false
    var loggedLock = false
    var catalogReady = false          // true once the existing-photo baseline is set
    var downloading = false           // a download is in flight — don't start another
    var refreshing = false            // a poll-triggered close→reopen is in flight
    var pollTicks = 0                 // 2s poll ticks since we started watching
    var retries = 0
    var lastNewest = ""
    var staleSince = Date()
    var lastStaleWarn = Date.distantPast
    var cycles = 0
    var pending: ICCameraFile?        // newer photo that streamed in mid-download
    var lastAdd = Date()              // --latest: when the last item streamed in
    var latestReadyAt: Date?          // --latest: catalog-ready time (settle window)
    func newer(_ a: ICCameraFile?, _ b: ICCameraFile?) -> ICCameraFile? {
        guard let a = a else { return b }; guard let b = b else { return a }
        return (a.creationDate ?? .distantPast) >= (b.creationDate ?? .distantPast) ? a : b
    }

    func start() {
        browser.delegate = self
        browser.browsedDeviceTypeMask = ICDeviceTypeMask(rawValue:
            ICDeviceTypeMask.camera.rawValue | ICDeviceLocationTypeMask.local.rawValue)!
        browser.start()
    }

    // --- browser ---
    func deviceBrowser(_ b: ICDeviceBrowser, didAdd device: ICDevice, moreComing: Bool) {
        guard let cam = device as? ICCameraDevice else { return }
        err("[iphone-import] found camera: \(cam.name ?? "?")")
        if listOnly {
            print(cam.name ?? "(unnamed camera)")
            if !moreComing { finish(0) }
            return
        }
        camera = cam
        cam.delegate = self
        cam.requestOpenSession()
    }
    func deviceBrowser(_ b: ICDeviceBrowser, didRemove d: ICDevice, moreGoing: Bool) {}

    // --- device session ---
    func device(_ device: ICDevice, didOpenSessionWithError error: Error?) {
        guard let error = error else {            // success → catalog will follow
            sessionOpen = true; wantRetry = false; unlockTries = 0
            return
        }
        let code = (error as NSError).code
        // -9943 == ICReturnDeviceIsPasscodeLocked. The phone is locked (or this
        // Mac isn't yet trusted, which iOS surfaces as "locked"). Flag a retry
        // (driven by the main-thread timer) instead of bailing, so you can start
        // the command and unlock the phone afterwards.
        if code == -9943 {
            if !loggedLock {
                loggedLock = true
                err("[iphone-import] iPhone is locked — unlock it now (and tap Trust if asked). Retrying for ~80s…")
            }
            // Fall back to the retry phase (also covers the phone re-locking mid-watch).
            sessionOpen = false; refreshing = false; wantRetry = true
            return
        }
        err("open session failed: \(error)")
        finish(2)
    }
    func device(_ device: ICDevice, didCloseSessionWithError error: Error?) {
        // A poll asked for a refresh: reopen so the catalog re-enumerates and we
        // can see any photo taken since the last scan.
        if refreshing, !done { (device as? ICCameraDevice)?.requestOpenSession() }
        else if !done { err("[iphone-import] session closed unexpectedly (\(String(describing: error))) — reopening"); (device as? ICCameraDevice)?.requestOpenSession() }
    }
    func didRemove(_ device: ICDevice) { err("[iphone-import] device removed"); finish(5) }
    func cameraDevice(_ camera: ICCameraDevice, didRenameItems items: [ICCameraItem]) {}
    func cameraDevice(_ camera: ICCameraDevice, didReceivePTPEvent eventData: Data) {}
    func cameraDeviceDidRemoveAccessRestriction(_ device: ICDevice) {}
    func cameraDeviceDidEnableAccessRestriction(_ device: ICDevice) {}
    func deviceDidBecomeReady(withCompleteContentCatalog device: ICCameraDevice) {
        let files = mediaFiles(device)
        if watch {
            // Don't decide yet: iOS streams items newer than icdd's cached catalog
            // via didAdd AFTER this. tick() decides once the stream goes quiet.
            refreshing = false; lastAdd = Date(); latestReadyAt = Date()
            return
        }
        if latest {
            err("[iphone-import] catalog ready, \(files.count) media item(s) — letting newer items stream in…")
            latestReadyAt = Date(); lastAdd = Date()
            return
        }
        if false {
            guard let newest = files.max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }) else {
                err("no media on device"); finish(3); return
            }
            download(device, newest)
        }
    }

    // Fast path: if the push event ever DOES fire for a fresh capture, take it.
    func cameraDevice(_ camera: ICCameraDevice, didAdd items: [ICCameraItem]) {
        if ProcessInfo.processInfo.environment["ICDEBUG"] != nil { for i in items { err("[didAdd \(Date())] \(i.name ?? "?")") } }
        lastAdd = Date(); return
        guard watch, !done, catalogReady else { return }
        let fresh = items.compactMap { $0 as? ICCameraFile }
            .filter { !baseline.contains($0.name ?? "") }
        guard let f = fresh.max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }) else { return }
        if downloading { pending = newer(pending, f); return }
        err("[iphone-import] new photo detected: \(f.name ?? "?")")
        downloading = true
        download(camera, f)
    }
    func cameraDevice(_ camera: ICCameraDevice, didRemove items: [ICCameraItem]) {}
    func cameraDeviceDidChangeCapability(_ camera: ICCameraDevice) {}
    func cameraDevice(_ camera: ICCameraDevice, didReceiveThumbnail t: CGImage?, for item: ICCameraItem, error: Error?) {}
    func cameraDevice(_ camera: ICCameraDevice, didReceiveMetadata m: [AnyHashable: Any]?, for item: ICCameraItem, error: Error?) {}

    func mediaFiles(_ device: ICCameraDevice) -> [ICCameraFile] {
        (device.mediaFiles ?? []).compactMap { $0 as? ICCameraFile }
    }

    // Called every 2s by the main-thread timer. Two jobs: (1) retry the session
    // open while the phone is still locked; (2) once watching, poll for a new
    // photo by forcing a catalog refresh (close→reopen re-enumerates).
    func tick() {
        guard !done, let cam = camera else { return }

        // Phase 1 — still trying to open the session (phone locked / untrusted).
        if !sessionOpen {
            guard wantRetry else { return }
            unlockTries += 1
            if !watch, unlockTries >= maxUnlockTries {
                err("open session still failing after \(unlockTries) tries — likely a Trust problem, not a lock.")
                finish(2); return
            }
            if unlockTries % 3 == 0 {
                err("[iphone-import] still waiting for unlock… (\(unlockTries)/\(maxUnlockTries))")
            }
            cam.requestOpenSession()
            return
        }

        // --latest settle: download newest once nothing new streamed for 2.5s (cap 25s).
        if latest, let r = latestReadyAt, !downloading {
            if Date().timeIntervalSince(lastAdd) >= 2.5 || Date().timeIntervalSince(r) >= 25 {
                guard let newest = mediaFiles(cam).max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }) else {
                    err("no media on device"); finish(3); return
                }
                if nameOnly { print(newest.name ?? ""); finish(0); return }
                downloading = true; download(cam, newest)
            }
            return
        }

        // Phase 2 — watching. Cycle: open → stream settles → compare → close → reopen.
        // (Closing BEFORE the stream settled was the old bug: new photos never arrived.)
        guard watch, !downloading, !refreshing, let r = latestReadyAt else { return }
        guard Date().timeIntervalSince(lastAdd) >= 2.5 || Date().timeIntervalSince(r) >= 25 else { return }
        let files = mediaFiles(cam)
        if !catalogReady {
            // An empty catalog right after a (re)plug is still loading: a baseline
            // taken now makes every old photo look "new" a cycle later (2026-12-22:
            // old camera-roll photos poured in after a replug, one landed as page 10).
            if files.isEmpty { latestReadyAt = nil; refreshing = true; cam.requestCloseSession(); return }
            // --since <epoch>: photos taken after that time count as unseen (backfill).
            baseline = Set(files.filter { f in since.map { (f.creationDate ?? .distantPast) < $0 } ?? true }.map { $0.name ?? "" })
            catalogReady = true
            if watchInitial, let n = files.max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }) {
                err("[iphone-import] initial newest: \(n.name ?? "?")")
                downloading = true; download(cam, n); return
            }
            err("[iphone-import] catalog settled, \(files.count) item(s) — watching. Take a shot…")
        } else {
            // Take the OLDEST unseen photo, one per cycle, so a burst of shots all
            // arrive in order (taking only the newest silently dropped the rest).
            // With --since, a photo must ALSO be dated after it: a late-loading
            // catalog can never smuggle old photos in as "unseen".
            let fresh = files.filter { f in !baseline.contains(f.name ?? "") && isPhoto(f)
                && (since.map { s in (f.creationDate ?? .distantPast) >= s } ?? true) }
            if let f = fresh.min(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }) {
                baseline.insert(f.name ?? "")
                err("[iphone-import] new photo detected: \(f.name ?? "?")")
                downloading = true; download(cam, f); return
            }
        }
        // Frozen-list alarm: iOS sometimes keeps handing back the same cached
        // photo list (only a cable replug refreshes it). Say so instead of
        // sitting silent while the user keeps shooting.
        let newestName = files.max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) })?.name ?? "?"
        if newestName != lastNewest { lastNewest = newestName; staleSince = Date() }
        else if Date().timeIntervalSince(staleSince) > 120, Date().timeIntervalSince(lastStaleWarn) > 120 {
            lastStaleWarn = Date()
            print("STALE newest still \(newestName) for \(Int(Date().timeIntervalSince(staleSince)))s — if you shot more, replug the cable + unlock"); fflush(stdout)
        }
        cycles += 1; if true { err("[iphone-import] cycle \(cycles): \(files.count) items, newest \(files.max(by: { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) })?.name ?? "?")") }
        latestReadyAt = nil; refreshing = true
        cam.requestCloseSession()   // → didCloseSession → reopen → fresh enumeration
    }

    func download(_ device: ICCameraDevice, _ file: ICCameraFile) {
        let dest = URL(fileURLWithPath: destDir!, isDirectory: true)
        let opts: [ICDownloadOption: Any] = [
            .downloadsDirectoryURL: dest,
            .overwrite: true,
        ]
        err("[iphone-import] downloading \(file.name ?? "?") → \(dest.path)")
        device.requestDownloadFile(file, options: opts, downloadDelegate: self,
                                   didDownloadSelector: #selector(didDownloadFile(_:error:options:contextInfo:)),
                                   contextInfo: nil)
    }

    // ICCameraDeviceDownloadDelegate
    func didDownloadFile(_ file: ICCameraFile, error: Error?,
                         options: [String: Any] = [:], contextInfo: UnsafeMutableRawPointer?) {
        if let error = error {
            // -9934: iOS is still writing a just-taken photo. In watch mode retry the
            // same file every 1s (up to 15x) instead of dying + full reconnect.
            if watch, retries < 15, let cam = camera {
                retries += 1
                err("[iphone-import] not ready yet (\((error as NSError).code)), retry \(retries)…")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.download(cam, file) }
                return
            }
            err("download failed: \(error)"); finish(4); return
        }
        retries = 0
        let name = (options[ICDownloadOption.savedFilename.rawValue] as? String) ?? file.name ?? "photo"
        let path = URL(fileURLWithPath: destDir!).appendingPathComponent(name).path
        print(path); fflush(stdout)
        if watch {
            downloading = false
            latestReadyAt = nil; refreshing = true
            camera?.requestCloseSession()
            return
        }
        finish(0)
    }
    func didReceiveDownloadProgress(for file: ICCameraFile,
                                    downloadedBytes: off_t, maxBytes: off_t) {}

    func finish(_ code: Int32) {
        if done { return }
        err("[iphone-import] exit \(code)")
        done = true; exitCode = code
        camera?.requestCloseSession()
        browser.stop()
        CFRunLoopStop(CFRunLoopGetMain())
    }
}

let imp = Importer()
imp.start()
// give --list a moment; --latest/--watch end via finish()
if listOnly { CFRunLoopRunInMode(.defaultMode, 4.0, false); imp.finish(0) }
else {
    // Main-thread repeating timer drives unlock-retry AND the watch poll. Created
    // + added on the same thread that runs CFRunLoopRun(), so it fires reliably
    // (a timer added from ImageCaptureCore's callback thread never wakes this loop).
    let retry = Timer(timeInterval: 2.0, repeats: true) { _ in imp.tick() }
    RunLoop.main.add(retry, forMode: .common)
    CFRunLoopRun()
}
exit(imp.exitCode)
