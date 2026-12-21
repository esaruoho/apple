// bookshoot-core — the Apple-native half of bin/bookshoot.
//   bookshoot-core pagenum <image>          → "<page-number or -> <text-lines>"
//   bookshoot-core pdf <out.pdf> <images…>   → one page per image, in the order given
// Vision (on-device) reads the printed page number: a digits-only line nearest the top or
// bottom edge. Images get their EXIF orientation applied first.
// FEATURE-CARD >> bookshoot/bookshoot.feature
import Foundation
import Vision
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

func load(_ path: String, max: Int = 2400) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                              kCGImageSourceCreateThumbnailWithTransform: true,
                              kCGImageSourceThumbnailMaxPixelSize: max]
    return CGImageSourceCreateThumbnailAtIndex(src, 0, o as CFDictionary)
}

func pageNumber(_ img: CGImage) -> (Int?, Int) {
    let r = VNRecognizeTextRequest()
    r.recognitionLevel = .accurate
    r.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: img).perform([r])
    let obs = r.results ?? []
    var best: (Int, Double)? = nil      // (number, distance from nearest top/bottom edge)
    for o in obs {
        guard let t = o.topCandidates(1).first?.string.trimmingCharacters(in: .whitespaces),
              t.count <= 3, let n = Int(t), n > 0 else { continue }
        let y = Double(o.boundingBox.midY)
        // A number hugging the very edge is the NEXT page peeking in behind (read "28" for 88,
        // "115" for 99 on 2026-12-21): push it to the back of the queue.
        let raw = min(y, 1 - y)
        let edge = raw < 0.025 ? raw + 1 : raw
        if best == nil || edge < best!.1 { best = (n, edge) }
    }
    return (best?.0, obs.count)
}

let a = Array(CommandLine.arguments.dropFirst())
guard let cmd = a.first else { print("usage: bookshoot-core pagenum <img> | pdf <out> <imgs…>"); exit(1) }
switch cmd {
case "pagenum":
    guard a.count == 2, let img = load(a[1]) else { print("- 0"); exit(0) }
    let (n, lines) = pageNumber(img)
    print("\(n.map(String.init) ?? "-") \(lines)")
case "pdf":
    guard a.count >= 3 else { exit(1) }
    var box = CGRect(x: 0, y: 0, width: 612, height: 792)
    guard let ctx = CGContext(URL(fileURLWithPath: a[1]) as CFURL, mediaBox: &box, nil) else { exit(2) }
    for p in a.dropFirst(2) {
        guard let img = load(p, max: 3000) else { FileHandle.standardError.write("skip \(p)\n".data(using: .utf8)!); continue }
        // Page sized to the photo at 200 dpi; JPEG-compressed through CGImageDestination.
        let w = CGFloat(img.width) * 72 / 200, h = CGFloat(img.height) * 72 / 200
        var r = CGRect(x: 0, y: 0, width: w, height: h)
        let d = NSMutableData()
        if let dst = CGImageDestinationCreateWithData(d, UTType.jpeg.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dst, img, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
            CGImageDestinationFinalize(dst)
        }
        let jp = CGDataProvider(data: d).flatMap { CGImage(jpegDataProviderSource: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent) } ?? img
        ctx.beginPage(mediaBox: &r)
        ctx.draw(jp, in: r)
        ctx.endPage()
    }
    ctx.closePDF()
default:
    exit(1)
}
