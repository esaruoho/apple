// Headless BookScanEngine test: synthetic pages → engine.feed → assert pages, PDF, TXT.
// Run: bookscan/tests/run.sh   (build.sh gates on it)
import Foundation
import AppKit
import CoreImage
import CoreText

func page(_ lines: [String], noise: Bool = false) -> CIImage {
    let w = 1200, h = 1600
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(noise ? CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1) : .white)
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    let font = CTFontCreateWithName("Helvetica" as CFString, 44, nil)
    for (i, t) in lines.enumerated() {
        let l = CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [.font: font, .foregroundColor: NSColor.black]))
        ctx.textPosition = CGPoint(x: 80, y: h - 140 - i * 70); CTLineDraw(l, ctx)
    }
    return CIImage(cgImage: ctx.makeImage()!)
}
var fails = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "ok   \(what)" : "FAIL \(what)"); if !ok { fails += 1 } }

let out = NSTemporaryDirectory() + "bookscan-test-\(getpid())"
let e = BookScanEngine(bookName: "t", outRoot: out)
e.steadySecs = 0
let p1 = page(["Magnetic amplifiers control energy", "with saturable reactor cores made", "of thin permalloy tape wound tightly",
               "around toroidal forms for the circuit", "engineers who design static devices"])
let p2 = page(["Chapter two describes hysteresis loops", "measured on ferrite samples under", "alternating fields of varying strength",
               "recorded carefully by the authors", "during their laboratory sessions"])
let dark = page([], noise: true)

for _ in 0..<4 { e.feed(p1) }                       // steady page → one capture
check(e.pagesCount == 1, "steady page captured once (got \(e.pagesCount))")
Thread.sleep(forTimeInterval: 1.1)
for _ in 0..<4 { e.feed(p1) }                       // holding still never re-shoots
check(e.pagesCount == 1, "same page held → no duplicate (got \(e.pagesCount))")
e.feed(dark)                                         // big motion = page turned → re-arm
for _ in 0..<4 { e.feed(p2) }
check(e.pagesCount == 2, "new page captured (got \(e.pagesCount))")
e.undo()
check(e.pagesCount == 1, "undo removes last page")
Thread.sleep(forTimeInterval: 1.1)
e.feed(dark); for _ in 0..<4 { e.feed(p2) }
check(e.pagesCount == 2, "page shown again after undo is captured")
e.finish()
let txt = (try? String(contentsOf: e.txtURL, encoding: .utf8)) ?? ""
check(txt.contains("permalloy") && txt.lowercased().contains("hysteresis"), "TXT has both pages' text")
check(FileManager.default.fileExists(atPath: e.pdfURL.path), "PDF written")
let jpgs = (try? FileManager.default.contentsOfDirectory(atPath: e.pagesDir.path)) ?? []
check(jpgs.filter { $0.hasSuffix(".jpg") }.count == 2, "2 page JPEGs on disk")
// addStill: a deliberate photo is always added (no steadiness / duplicate check)
let s2 = BookScanEngine(bookName: "still", outRoot: out)
let ctxImg = CIContext().createCGImage(p1, from: p1.extent)!
s2.addStill(ctxImg); s2.addStill(ctxImg)
s2.ocrQueue.sync {}; Thread.sleep(forTimeInterval: 0.5); s2.finish()
check(s2.pagesCount == 2, "addStill adds every photo (got \(s2.pagesCount))")
let t2 = (try? String(contentsOf: s2.txtURL, encoding: .utf8)) ?? ""
check(t2.contains("permalloy"), "addStill page is OCR'd into the TXT")
// Burst: 3 photos then finish() at once, no sleeps. Every photo must be a page with its own
// file (regression 2026-12-19: a background hop gave 3 photos → 2 pages, one file overwritten).
let s3 = BookScanEngine(bookName: "burst", outRoot: out)
s3.addStill(ctxImg); s3.addStill(ctxImg); s3.addStill(ctxImg)
s3.finish()
let burstFiles = ((try? FileManager.default.contentsOfDirectory(atPath: s3.pagesDir.path)) ?? []).filter { $0.hasSuffix(".jpg") }
check(s3.pagesCount == 3 && burstFiles.count == 3, "burst of 3 photos → 3 pages, 3 files (got \(s3.pagesCount), \(burstFiles.count))")
try? FileManager.default.removeItem(atPath: out)
print(fails == 0 ? "ALL PASS" : "\(fails) FAILED"); exit(fails == 0 ? 0 : 1)
