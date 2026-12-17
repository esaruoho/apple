// BookScan — "show the book to the agent".
// Wave the iPhone (Continuity Camera) at a page; when the page is steady and NEW,
// it is captured, perspective-flattened, OCR'd on the Neural Engine, and appended
// to a searchable PDF that is rewritten after every page. You hear "next" when the
// next page can be shown.
//
// Idea page: wiki/apple-could-do-it/show-the-book.md
// FEATURE-CARD >> bookscan/bookscan.feature
//
// Usage (via bin/bookscan, which execs this in-bundle binary):
//   bookscan [name] [--device <substr>] [--steady 0.6] [--same 0.6] [--say] [--list] [--out DIR]
// While running, type + Enter:  u = undo last page · p = pause/resume · q = finish

import Foundation
import AVFoundation
import AppKit
import CoreImage
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Vision

// ---- args ------------------------------------------------------------------
var args = Array(CommandLine.arguments.dropFirst())
func popFlag(_ n: String) -> String? {
    guard let i = args.firstIndex(of: n), i + 1 < args.count else { return nil }
    let v = args[i + 1]; args.removeSubrange(i...(i + 1)); return v
}
func popBool(_ n: String) -> Bool { let h = args.contains(n); args.removeAll { $0 == n }; return h }
let listOnly = popBool("--list")
let speak = popBool("--say")
let deviceMatch = popFlag("--device")
let steadySecs = Double(popFlag("--steady") ?? "0.6") ?? 0.6      // how long the page must hold still
let sameThresh = Double(popFlag("--same") ?? "0.5") ?? 0.5        // word overlap ≥ this = same page
let outRoot = popFlag("--out") ?? (NSHomeDirectory() + "/Documents/BookScan")
let fmt = DateFormatter(); fmt.dateFormat = "yyyy-MM-dd-HHmmss"
let bookName = args.first ?? "book-\(fmt.string(from: Date()))"

func err(_ s: String) { FileHandle.standardError.write((s + "\n").data(using: .utf8)!) }

// ---- device ------------------------------------------------------------------
let discovery = AVCaptureDevice.DiscoverySession(
    deviceTypes: [.continuityCamera, .external, .builtInWideAngleCamera],
    mediaType: .video, position: .unspecified)
if listOnly {
    for d in discovery.devices { print("• \(d.localizedName)  [\(d.deviceType.rawValue)]") }
    exit(0)
}
func pickDevice() -> AVCaptureDevice? {
    let ds = discovery.devices
    if let m = deviceMatch { return ds.first { $0.localizedName.range(of: m, options: .caseInsensitive) != nil } }
    return ds.first { $0.deviceType == .continuityCamera }
}
guard let device = pickDevice() else {
    err("No Continuity Camera found. Bring the iPhone near (same Apple ID, BT+Wi-Fi on, or USB),")
    err("lock it, keep it still for a moment, or pick another camera: bookscan --list / --device X")
    exit(2)
}

// ---- output ------------------------------------------------------------------
let bookDir = URL(fileURLWithPath: outRoot).appendingPathComponent(bookName)
let pagesDir = bookDir.appendingPathComponent("pages")
try? FileManager.default.createDirectory(at: pagesDir, withIntermediateDirectories: true)
let pdfURL = bookDir.appendingPathComponent("\(bookName).pdf")
let txtURL = bookDir.appendingPathComponent("\(bookName).txt")

// ---- feedback ----------------------------------------------------------------
func sound(_ name: String) { NSSound(named: NSSound.Name(name))?.play() }
func say(_ s: String) {
    guard speak else { return }
    let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = [s]
    try? p.run()
}
var lastStatus = ""
func status(_ s: String) {
    guard s != lastStatus else { return }
    lastStatus = s
    FileHandle.standardError.write("\r\u{1B}[2K\(s)".data(using: .utf8)!)
}
func announce(_ s: String) { FileHandle.standardError.write("\r\u{1B}[2K\(s)\n".data(using: .utf8)!); lastStatus = "" }

// ---- pages -------------------------------------------------------------------
struct Line: Codable { let text: String; let x, y, w, h: Double }   // normalised, origin bottom-left
struct Page { let jpg: URL; let width: Int; let height: Int; var lines: [Line] }
var pages: [Page] = []
let pagesLock = NSLock()

func words(_ s: String) -> Set<String> {
    Set(s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 2 })
}
func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
    if a.isEmpty || b.isEmpty { return 0 }
    return Double(a.intersection(b).count) / Double(min(a.count, b.count))
}

// The phone is usually held in portrait while the frames arrive landscape, so the
// page comes out sideways. Vertical text lines (boxes taller than wide) → try both
// 90° turns and keep the one the fast OCR reads best. Returns the upright image
// plus its fast-OCR lines (reused for the duplicate check).
let rotCtx = CIContext()
func rotated(_ cg: CGImage, _ o: CGImagePropertyOrientation) -> CGImage {
    let im = CIImage(cgImage: cg).oriented(o)
    return rotCtx.createCGImage(im, from: im.extent) ?? cg
}
func readScore(_ ls: [Line]) -> Int { ls.reduce(0) { $0 + $1.text.filter(\.isLetter).count } }
func upright(_ cg: CGImage) -> (CGImage, [Line]) {
    let first = ocr(cg, fast: true)
    let tall = first.filter { $0.h * Double(cg.height) > $0.w * Double(cg.width) }.count
    if first.count >= 3 && tall * 2 < first.count { return (cg, first) }   // already horizontal
    var best = (cg, first, readScore(first))
    for o in [CGImagePropertyOrientation.right, .left, .down] {
        let r = rotated(cg, o); let ls = ocr(r, fast: true); let sc = readScore(ls)
        if sc > best.2 { best = (r, ls, sc) }
    }
    return (best.0, best.1)
}

func ocr(_ cg: CGImage, fast: Bool) -> [Line] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = fast ? .fast : .accurate
    req.usesLanguageCorrection = !fast
    try? VNImageRequestHandler(cgImage: cg).perform([req])
    return (req.results ?? []).compactMap { o in
        guard let t = o.topCandidates(1).first?.string else { return nil }
        let b = o.boundingBox
        return Line(text: t, x: b.minX, y: b.minY, w: b.width, h: b.height)
    }
}

// Rewrites the whole PDF: page JPEGs pass through un-recompressed (DCT passthrough),
// with an invisible text layer so the PDF is searchable/selectable.
func writePDF() {
    pagesLock.lock(); let snap = pages; pagesLock.unlock()
    let tmp = pdfURL.deletingLastPathComponent().appendingPathComponent(".\(bookName).pdf.tmp")
    guard let ctx = CGContext(tmp as CFURL, mediaBox: nil, nil) else { return }
    for p in snap {
        // 150 dpi-ish page size: points = pixels * 72/150
        let scale = 72.0 / 150.0
        var box = CGRect(x: 0, y: 0, width: Double(p.width) * scale, height: Double(p.height) * scale)
        ctx.beginPage(mediaBox: &box)
        if let prov = CGDataProvider(url: p.jpg as CFURL),
           let img = CGImage(jpegDataProviderSource: prov, decode: nil, shouldInterpolate: true, intent: .defaultIntent) {
            ctx.draw(img, in: box)
        }
        ctx.setTextDrawingMode(.invisible)
        for l in p.lines {
            let r = CGRect(x: l.x * box.width, y: l.y * box.height, width: l.w * box.width, height: l.h * box.height)
            let font = CTFontCreateWithName("Helvetica" as CFString, max(r.height * 0.8, 1), nil)
            let attr = NSAttributedString(string: l.text, attributes: [.font: font])
            let line = CTLineCreateWithAttributedString(attr)
            let natural = CTLineGetTypographicBounds(line, nil, nil, nil)
            ctx.saveGState()
            ctx.textPosition = .zero
            ctx.translateBy(x: r.minX, y: r.minY + r.height * 0.15)
            if natural > 0 { ctx.scaleBy(x: r.width / natural, y: 1) }   // stretch to the box so selection lines up
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
        ctx.endPage()
    }
    ctx.closePDF()
    try? FileManager.default.removeItem(at: pdfURL)
    try? FileManager.default.moveItem(at: tmp, to: pdfURL)
    let text = snap.enumerated().map { "=== page \($0.offset + 1) ===\n" + $0.element.lines.map(\.text).joined(separator: "\n") }
    try? text.joined(separator: "\n\n").write(to: txtURL, atomically: true, encoding: .utf8)
}

// ---- the watcher ---------------------------------------------------------------
final class Watcher: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let ci = CIContext()
    var busy = false
    var paused = false
    var lastQuad: [CGPoint]? = nil
    var steadySince: Date? = nil
    var recentWords: [Set<String>] = []   // last 3 captured pages (duplicate guard)
    var cooldownUntil = Date.distantPast
    var frameN = 0

    func captureOutput(_ output: AVCaptureOutput, didOutput sb: CMSampleBuffer, from c: AVCaptureConnection) {
        frameN += 1
        if busy || paused || frameN % 3 != 0 { return }      // ~10 fps of analysis is plenty
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        busy = true; defer { busy = false }
        let frame = CIImage(cvPixelBuffer: pb)

        let seg = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(ciImage: frame).perform([seg])
        guard let q = seg.results?.first, q.confidence > 0.6 else {
            lastQuad = nil; steadySince = nil
            status(Date() < cooldownUntil ? "✅ got it — turn the page…" : "🔍 looking for a page…  (\(pagesCount()) captured)")
            return
        }
        let quad = [q.topLeft, q.topRight, q.bottomRight, q.bottomLeft]
        let area = polygonArea(quad)
        // Page running off the edge of the picture → letters get cut. Ask to back off.
        if quad.contains(where: { $0.x < 0.015 || $0.x > 0.985 || $0.y < 0.015 || $0.y > 0.985 }) {
            steadySince = nil; status("🔙 move back — the page is cut off at the edge"); return
        }
        if area < 0.12 { steadySince = nil; status("↔️  come closer — page fills only \(Int(area * 100))% of the view"); return }

        let moved = lastQuad.map { zip($0, quad).map { hypot($0.x - $1.x, $0.y - $1.y) }.max() ?? 1 } ?? 1
        lastQuad = quad
        if moved > 0.015 { steadySince = nil; status("✋ hold steady…"); return }
        if steadySince == nil { steadySince = Date() }
        let held = Date().timeIntervalSince(steadySince!)
        if held < steadySecs { status("✋ hold steady… \(Int(held / steadySecs * 100))%"); return }
        if Date() < cooldownUntil { return }

        // Steady page. Flatten it and decide whether it is NEW.
        let ext = frame.extent
        func px(_ p: CGPoint) -> CIVector { CIVector(x: p.x * ext.width, y: p.y * ext.height) }
        let flat = frame.applyingFilter("CIPerspectiveCorrection", parameters: [
            "inputTopLeft": px(q.topLeft), "inputTopRight": px(q.topRight),
            "inputBottomRight": px(q.bottomRight), "inputBottomLeft": px(q.bottomLeft)])
        guard let raw = ci.createCGImage(flat, from: flat.extent) else { return }
        let (cg, quickLines) = upright(raw)
        let quick = words(quickLines.map(\.text).joined(separator: " "))
        let ov = recentWords.map { overlap(quick, $0) }.max() ?? 0
        if ov >= sameThresh {
            status("📄 same page as last (\(Int(ov * 100))% match) — turn the page…")
            return
        }
        capture(cg, quickWords: quick)
    }

    func capture(_ cg: CGImage, quickWords: Set<String>) {
        let n = pagesCount() + 1
        let url = pagesDir.appendingPathComponent(String(format: "%04d.jpg", n))
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality as String: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return }
        recentWords.append(quickWords); if recentWords.count > 3 { recentWords.removeFirst() }
        cooldownUntil = Date().addingTimeInterval(1.0)
        steadySince = nil
        sound("Tink")
        announce("📸 page \(n) captured (\(cg.width)×\(cg.height)) — next page!")
        say("next")
        pagesLock.lock(); pages.append(Page(jpg: url, width: cg.width, height: cg.height, lines: [])); pagesLock.unlock()
        // Accurate OCR + PDF rewrite off the camera path.
        ocrQueue.async {
            let lines = ocr(cg, fast: false)
            pagesLock.lock()
            if let i = pages.firstIndex(where: { $0.jpg == url }) { pages[i].lines = lines }
            pagesLock.unlock()
            writePDF()
        }
    }

    func undo() {
        pagesLock.lock()
        guard let last = pages.popLast() else { pagesLock.unlock(); announce("nothing to undo"); return }
        pagesLock.unlock()
        try? FileManager.default.removeItem(at: last.jpg)
        if !recentWords.isEmpty { recentWords.removeLast() }
        ocrQueue.async { writePDF() }
        sound("Funk"); announce("↩️  removed page \(pagesCount() + 1) — show it again")
    }
}
let ocrQueue = DispatchQueue(label: "bookscan.ocr")
func pagesCount() -> Int { pagesLock.lock(); defer { pagesLock.unlock() }; return pages.count }
func polygonArea(_ p: [CGPoint]) -> Double {
    var a = 0.0
    for i in 0..<p.count { let j = (i + 1) % p.count; a += p[i].x * p[j].y - p[j].x * p[i].y }
    return abs(a) / 2
}

// ---- session -----------------------------------------------------------------
func vdim(_ f: AVCaptureDevice.Format) -> Int {
    let d = CMVideoFormatDescriptionGetDimensions(f.formatDescription); return Int(d.width) * Int(d.height)
}
let session = AVCaptureSession()
let watcher = Watcher()
session.beginConfiguration()
do { session.addInput(try AVCaptureDeviceInput(device: device)) } catch { err("camera input failed: \(error)"); exit(3) }
if let best = device.formats.max(by: { vdim($0) < vdim($1) }), (try? device.lockForConfiguration()) != nil {
    device.activeFormat = best; device.unlockForConfiguration()
}
let out = AVCaptureVideoDataOutput()
out.alwaysDiscardsLateVideoFrames = true
out.setSampleBufferDelegate(watcher, queue: DispatchQueue(label: "bookscan.frames"))
session.addOutput(out)
session.commitConfiguration()
let dims = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
err("📚 BookScan — \(device.localizedName) at \(dims.width)×\(dims.height)")
err("   saving to \(bookDir.path)")
err("   show a page, hold it steady; you'll hear a tink + 'next'.  Type u⏎ undo · p⏎ pause · q⏎ finish\n")
session.startRunning()
say("ready")

func finish() -> Never {
    session.stopRunning()
    ocrQueue.sync { writePDF() }
    announce("\n📕 done — \(pagesCount()) pages\n   \(pdfURL.path)\n   \(txtURL.path)")
    exit(0)
}
signal(SIGINT, SIG_IGN)
let sigint = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
sigint.setEventHandler { finish() }
sigint.resume()

DispatchQueue.global().async {
    while let line = readLine() {
        switch line.trimmingCharacters(in: .whitespaces).lowercased() {
        case "u": watcher.undo()
        case "p": watcher.paused.toggle(); announce(watcher.paused ? "⏸  paused (p⏎ to resume)" : "▶️  resumed")
        case "q": DispatchQueue.main.async { finish() }
        default: break
        }
    }
}
dispatchMain()
