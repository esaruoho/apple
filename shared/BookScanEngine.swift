// BookScanEngine — frames in, pages out. The scanning core shared by bin/bookscan (CLI + window)
// and GlassMirror (right-click Scan Book…). No window, no device choice, no globals.
//
// Feed it frames (as an AVCaptureVideoDataOutput delegate, or feed(_:) with a CIImage). When a page
// is steady and NEW it is perspective-flattened, turned upright, OCR'd (Neural Engine), saved as
// pages/NNNN.jpg, and the searchable <name>.pdf + <name>.txt are rewritten after every page.
//
// Design: analysis/glassmirror-bookscan-architecture-2026-12-19.md
// FEATURE-CARD >> bookscan/bookscan.feature
import Foundation
import AVFoundation
import AppKit
import CoreImage
import CoreText
import ImageIO
import UniformTypeIdentifiers
import Vision

struct BookScanLine: Codable { let text: String; let x, y, w, h: Double }   // normalised, origin bottom-left
struct BookScanPage { let jpg: URL; let width: Int; let height: Int; var lines: [BookScanLine] }

enum BookScanText {
    static func words(_ s: String) -> Set<String> {
        Set(s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { $0.count > 2 })
    }
    static func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
        if a.isEmpty || b.isEmpty { return 0 }
        return Double(a.intersection(b).count) / Double(min(a.count, b.count))
    }
    static func polygonArea(_ p: [CGPoint]) -> Double {
        var a = 0.0
        for i in 0..<p.count { let j = (i + 1) % p.count; a += p[i].x * p[j].y - p[j].x * p[i].y }
        return abs(a) / 2
    }
    static func ocr(_ cg: CGImage, fast: Bool) -> [BookScanLine] {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = fast ? .fast : .accurate
        req.usesLanguageCorrection = !fast
        try? VNImageRequestHandler(cgImage: cg).perform([req])
        return (req.results ?? []).compactMap { o in
            guard let t = o.topCandidates(1).first?.string else { return nil }
            let b = o.boundingBox
            return BookScanLine(text: t, x: b.minX, y: b.minY, w: b.width, h: b.height)
        }
    }
    static let rotCtx = CIContext()
    static func rotated(_ cg: CGImage, _ o: CGImagePropertyOrientation) -> CGImage {
        let im = CIImage(cgImage: cg).oriented(o)
        return rotCtx.createCGImage(im, from: im.extent) ?? cg
    }
    static func readScore(_ ls: [BookScanLine]) -> Int { ls.reduce(0) { $0 + $1.text.filter(\.isLetter).count } }
    /// A page held sideways has text boxes taller than wide → try the turns, keep the one OCR reads best.
    static func upright(_ cg: CGImage) -> (CGImage, [BookScanLine]) {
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
}

final class BookScanEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    // ---- config ----
    let bookName: String
    let bookDir, pagesDir, pdfURL, txtURL: URL
    var steadySecs = 0.5       // how long the page must hold still
    var sameThresh = 0.5       // word overlap ≥ this = same page
    var steadyMotion = 6.0     // mean thumbnail change below this = still
    var speak = false
    /// Fixed-position crop applied to every frame BEFORE analysis, normalised (origin bottom-left).
    /// Used to cut away the iPhone Camera app's buttons when scanning the phone's screen.
    var cropRect: CGRect? = nil

    // ---- callbacks (called on the frame queue unless noted) ----
    /// (text, isAnnouncement). Announcements are one-off events; plain status repeats are deduplicated.
    var onStatus: ((String, Bool) -> Void)?
    var onQuad: (([CGPoint]?, NSColor) -> Void)?
    var onCapture: ((CGImage, Int) -> Void)?

    // ---- state ----
    private(set) var pages: [BookScanPage] = []
    private let pagesLock = NSLock()
    let ocrQueue = DispatchQueue(label: "bookscan.ocr")
    private let ci = CIContext()
    private var logHandle: FileHandle?
    private var busy = false
    var paused = false
    var forceNext = false
    private var steadySince: Date?
    private var recentWords: [Set<String>] = []   // last 3 captured pages (duplicate guard)
    private var cooldownUntil = Date.distantPast
    private var frameN = 0
    // One shot per page: after a capture we are DISARMED until the page changes.
    private var armed = true
    private var lastCompare = Date.distantPast
    private var lastStatus = ""
    private(set) var frameSize = CGSize(width: 16, height: 9)   // size of the analysed frame
    private var prevThumb: [UInt8]?

    init(bookName: String, outRoot: String) {
        self.bookName = bookName
        bookDir = URL(fileURLWithPath: outRoot).appendingPathComponent(bookName)
        pagesDir = bookDir.appendingPathComponent("pages")
        pdfURL = bookDir.appendingPathComponent("\(bookName).pdf")
        txtURL = bookDir.appendingPathComponent("\(bookName).txt")
        super.init()
        try? FileManager.default.createDirectory(at: pagesDir, withIntermediateDirectories: true)
        let logURL = bookDir.appendingPathComponent("bookscan.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        logHandle = try? FileHandle(forWritingTo: logURL)
    }

    var pagesCount: Int { pagesLock.lock(); defer { pagesLock.unlock() }; return pages.count }

    // ---- feedback ----
    private func log(_ s: String) {
        logHandle?.write((String(format: "%.2f ", Date().timeIntervalSince1970) + s + "\n").data(using: .utf8)!)
    }
    private func status(_ s: String) { guard s != lastStatus else { return }; lastStatus = s; onStatus?(s, false) }
    func announce(_ s: String) { lastStatus = ""; onStatus?(s, true) }
    private func sound(_ n: String) { NSSound(named: NSSound.Name(n))?.play() }
    private func say(_ s: String) {
        guard speak else { return }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/say"); p.arguments = [s]
        try? p.run()
    }

    // Whole-picture motion: mean brightness change of a 48×36 thumbnail (0…255).
    private func motion(_ img: CIImage) -> Double {
        let w = 48, h = 36
        let sx = CGFloat(w) / img.extent.width, sy = CGFloat(h) / img.extent.height
        let small = img.transformed(by: CGAffineTransform(scaleX: sx, y: sy))
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        ci.render(small, toBitmap: &buf, rowBytes: w * 4,
                  bounds: CGRect(x: small.extent.minX, y: small.extent.minY, width: CGFloat(w), height: CGFloat(h)),
                  format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        let g = stride(from: 0, to: buf.count, by: 4).map { buf[$0 + 1] }
        defer { prevThumb = g }
        guard let p = prevThumb, p.count == g.count else { return 255 }
        return Double(zip(p, g).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(g.count)
    }

    // ---- frames in ----
    func captureOutput(_ output: AVCaptureOutput, didOutput sb: CMSampleBuffer, from c: AVCaptureConnection) {
        frameN += 1
        if busy || paused || frameN % 3 != 0 { return }      // ~10 fps of analysis is plenty
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        feed(CIImage(cvPixelBuffer: pb))
    }

    /// Analyse one frame. Public so tests (and other sources) can drive the engine without a camera.
    func feed(_ input: CIImage) {
        busy = true; defer { busy = false }
        var frame = input
        if let c = cropRect {
            let e = input.extent
            let r = CGRect(x: e.minX + c.minX * e.width, y: e.minY + c.minY * e.height,
                           width: c.width * e.width, height: c.height * e.height)
            frame = input.cropped(to: r).transformed(by: CGAffineTransform(translationX: -r.minX, y: -r.minY))
        }
        frameSize = frame.extent.size
        let mo = motion(frame)

        // Page outline is OPTIONAL: used to crop when found, otherwise the whole frame is used.
        let seg = VNDetectDocumentSegmentationRequest()
        try? VNImageRequestHandler(ciImage: frame).perform([seg])
        var quad: [CGPoint]? = nil
        if let q = seg.results?.first, q.confidence > 0.5 {
            let qd = [q.topLeft, q.topRight, q.bottomRight, q.bottomLeft]
            if BookScanText.polygonArea(qd) >= 0.12 { quad = qd }
        }

        // Re-arm after a capture once the page clearly changes (page turning / phone moved).
        if !armed && mo > 25 { armed = true }

        let still = mo < steadyMotion
        if still { if steadySince == nil { steadySince = Date() } } else { steadySince = nil }
        let held = steadySince.map { Date().timeIntervalSince($0) } ?? 0
        log(String(format: "motion=%.1f still=%@ held=%.2f quad=%@ armed=%@", mo, still ? "y" : "n", held, quad == nil ? "none" : "yes", armed ? "y" : "n"))

        if !armed && !forceNext {
            onQuad?(quad, .systemGreen)
            status("✅ Page \(pagesCount) saved — turn the page")
            // Turned the page in place with little motion? Compare text at most once a second.
            guard still, Date().timeIntervalSince(lastCompare) > 1.0 else { return }
            lastCompare = Date()
        } else if !forceNext {
            if held < steadySecs { onQuad?(quad, .systemYellow); status(quad == nil ? "📖 Hold the phone over the page…" : "✋ Hold still…"); return }
        }
        if Date() < cooldownUntil { return }

        var img = frame
        if let q = quad {
            let ext = frame.extent
            func px(_ p: CGPoint) -> CIVector { CIVector(x: p.x * ext.width, y: p.y * ext.height) }
            img = frame.applyingFilter("CIPerspectiveCorrection", parameters: [
                "inputTopLeft": px(q[0]), "inputTopRight": px(q[1]),
                "inputBottomRight": px(q[2]), "inputBottomLeft": px(q[3])])
        }
        guard let raw = ci.createCGImage(img, from: img.extent) else { return }
        let (cg, quickLines) = BookScanText.upright(raw)
        let quick = BookScanText.words(quickLines.map(\.text).joined(separator: " "))
        log("candidate: \(quick.count) words")
        if quick.count < 8 && !forceNext { status("🔍 I don't see text yet — closer or more light"); return }
        let ov = recentWords.map { BookScanText.overlap(quick, $0) }.max() ?? 0
        if ov >= sameThresh && !forceNext {
            armed = false
            status("✅ Page \(pagesCount) saved — turn the page")
            return
        }
        forceNext = false
        onQuad?(quad, .systemGreen)
        capture(cg, quickWords: quick)
    }

    /// A deliberate photo (e.g. the iPhone's own shutter): no steadiness or duplicate check —
    /// find the page, flatten it, turn it upright, add it. Runs off the caller's thread.
    func addStill(_ photo: CGImage) {
        ocrQueue.async {   // serialise with OCR/PDF work
            let input = CIImage(cgImage: photo)
            let seg = VNDetectDocumentSegmentationRequest()
            try? VNImageRequestHandler(ciImage: input).perform([seg])
            var img = input
            var foundPage = false
            if let q = seg.results?.first, q.confidence > 0.5 {
                let qd = [q.topLeft, q.topRight, q.bottomRight, q.bottomLeft]
                if BookScanText.polygonArea(qd) >= 0.12 {
                    foundPage = true
                    let ext = input.extent
                    func px(_ p: CGPoint) -> CIVector { CIVector(x: p.x * ext.width, y: p.y * ext.height) }
                    img = input.applyingFilter("CIPerspectiveCorrection", parameters: [
                        "inputTopLeft": px(qd[0]), "inputTopRight": px(qd[1]),
                        "inputBottomRight": px(qd[2]), "inputBottomLeft": px(qd[3])])
                }
            }
            guard let raw = self.ci.createCGImage(img, from: img.extent) else { return }
            let (cg, quick) = BookScanText.upright(raw)
            self.log("still: \(photo.width)×\(photo.height) → page \(cg.width)×\(cg.height), \(quick.count) lines")
            // Not a page (no page outline AND almost no text): a holiday photo or a selfie that
            // turned up on the phone must never land in the book (2026-12-19: a family photo did).
            if !foundPage && quick.count < 5 {
                self.log("  skipped: not a book page")
                DispatchQueue.main.async { self.onStatus?("⏭ Skipped a photo that isn't a book page", false) }
                return
            }
            // Save IN ORDER on this serial queue. (A background hop let two photos take the same
            // page number and finish() run before the last page was saved: 3 photos → 2 pages.)
            self.capture(cg, quickWords: [])
        }
    }

    /// Load a photo file (HEIC/JPEG/…) applying its EXIF orientation; longest side capped at maxPixels.
    static func loadPhoto(_ url: URL, maxPixels: Int = 6000) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixels]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    // ---- pages out ----
    private func capture(_ cg: CGImage, quickWords: Set<String>) {
        let n = pagesCount + 1
        let url = pagesDir.appendingPathComponent(String(format: "%04d.jpg", n))
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, cg, [kCGImageDestinationLossyCompressionQuality as String: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return }
        recentWords.append(quickWords); if recentWords.count > 3 { recentWords.removeFirst() }
        cooldownUntil = Date().addingTimeInterval(1.0)
        steadySince = nil
        armed = false
        onCapture?(cg, n)
        sound("Tink")
        announce("📸 page \(n) captured (\(cg.width)×\(cg.height)) — next page!")
        say("next")
        pagesLock.lock(); pages.append(BookScanPage(jpg: url, width: cg.width, height: cg.height, lines: [])); pagesLock.unlock()
        ocrQueue.async {   // accurate OCR + PDF rewrite off the camera path
            let lines = BookScanText.ocr(cg, fast: false)
            self.pagesLock.lock()
            if let i = self.pages.firstIndex(where: { $0.jpg == url }) { self.pages[i].lines = lines }
            self.pagesLock.unlock()
            self.writePDF()
        }
    }

    func undo() {
        pagesLock.lock()
        guard let last = pages.popLast() else { pagesLock.unlock(); announce("nothing to undo"); return }
        pagesLock.unlock()
        try? FileManager.default.removeItem(at: last.jpg)
        if !recentWords.isEmpty { recentWords.removeLast() }
        armed = true
        ocrQueue.async { self.writePDF() }
        sound("Funk"); announce("↩️  removed page \(pagesCount + 1) — show it again")
    }

    func togglePause() {
        paused.toggle(); announce(paused ? "⏸  Paused — press P to resume" : "▶️  Resumed")
    }
    func takeNow() { forceNext = true; announce("📸 Taking it now…") }

    /// Waits for pending OCR, writes the final PDF + TXT, returns the page count.
    @discardableResult func finish() -> Int {
        ocrQueue.sync { writePDF() }
        return pagesCount
    }

    // Rewrites the whole PDF: page JPEGs pass through un-recompressed, with an invisible
    // text layer so the PDF is searchable/selectable.
    func writePDF() {
        pagesLock.lock(); let snap = pages; pagesLock.unlock()
        let tmp = bookDir.appendingPathComponent(".\(bookName).pdf.tmp")
        guard let ctx = CGContext(tmp as CFURL, mediaBox: nil, nil) else { return }
        for p in snap {
            let scale = 72.0 / 150.0   // 150 dpi-ish page size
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
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: l.text, attributes: [.font: font]))
                let natural = CTLineGetTypographicBounds(line, nil, nil, nil)
                ctx.saveGState()
                ctx.textPosition = .zero
                ctx.translateBy(x: r.minX, y: r.minY + r.height * 0.15)
                if natural > 0 { ctx.scaleBy(x: r.width / natural, y: 1) }   // stretch so selection lines up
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
}
