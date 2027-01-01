// SayTVZoom — mark a part of a board and get more about it (Mac only).
//
// Drag across the board on screen, then say "zoom" (or press the gold button). SayTV reads the
// words in the marked part (Apple's Vision, on this Mac) and looks for more about them in two places:
//   · other board sets whose names share those words (SayTVDecks.related)
//   · the Xanadu archive of verified quotations: ~/work/xanadu/mentors/xanadu_mcp.py --call ask,
//     the same question its MCP server answers. It runs on this Mac; nothing goes out.
// Say a number to open a board that was found, "back" to return to the board.
// Which words do what is pure logic: SayZoom in SayTVCore.swift.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import SwiftUI
import AppKit
import Vision

enum SayTVZoom {
    /// The marked part of a picture file (fractions, origin top left), or all of it.
    static func crop(_ file: String, to mark: CGRect?) -> CGImage? {
        guard let image = NSImage(contentsOfFile: file), let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        guard let mark, mark.width > 0.01, mark.height > 0.01 else { return cg }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        return cg.cropping(to: CGRect(x: mark.minX * w, y: mark.minY * h, width: mark.width * w, height: mark.height * h).integral) ?? cg
    }

    /// The words Vision can read in a picture, top to bottom.
    static func read(_ image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try? VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    }

    /// Passages from the Xanadu archive that answer a question. Throws with a plain reason.
    static func archive(_ question: String, k: Int = 3) throws -> [SayZoomFound.Quote] {
        let env = ProcessInfo.processInfo.environment
        let script = env["SAYTV_XANADU"] ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("work/xanadu/mentors/xanadu_mcp.py").path
        guard FileManager.default.fileExists(atPath: script) else { throw SayTVPainter.Unavailable(why: "The Xanadu archive is not on this Mac.") }
        let args = try JSONSerialization.data(withJSONObject: ["question": question, "k": k])
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/bin/bash")
        job.arguments = ["-lc", "python3 \"$0\" --call ask \"$1\" 2>/dev/null", script, String(decoding: args, as: UTF8.self)]   // a login shell: the python Terminal uses
        let pipe = Pipe()
        job.standardOutput = pipe
        job.standardError = FileHandle.nullDevice
        job.standardInput = FileHandle.nullDevice
        try job.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        job.waitUntilExit()
        guard let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw SayTVPainter.Unavailable(why: "The Xanadu archive did not answer.")
        }
        return rows.compactMap { r in
            guard let id = r["id"] as? String, let words = r["words"] as? String else { return nil }
            return .init(id: id, who: r["who"] as? String ?? "", title: r["title"] as? String ?? "", words: words)
        }
    }
}

/// The marked part, large, and beside it what was found about it.
struct ZoomLayer: View {
    let found: SayZoomFound
    let unit: CGFloat
    let model: SayTVModel

    private static let gold = Color(red: 1.0, green: 0.89, blue: 0.48)

    var body: some View {
        ZStack {
            Color.black.opacity(0.975).ignoresSafeArea()
            HStack(alignment: .top, spacing: unit * 0.04) {
                VStack(alignment: .leading, spacing: unit * 0.02) {
                    if let crop = found.crop {
                        Image(decorative: crop, scale: 1).resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: unit * 0.012))
                            .overlay(RoundedRectangle(cornerRadius: unit * 0.012).stroke(Self.gold, lineWidth: max(2, unit * 0.004)))
                    }
                    if !found.text.isEmpty {
                        Text("looked for: " + SayZoom.keywords(found.text).prefix(12).joined(separator: " · "))
                            .font(.system(size: unit * 0.02, design: .rounded)).foregroundStyle(.white.opacity(0.55)).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: unit * 0.016) {
                    head("More boards", "rectangle.stack")
                    if found.boards.isEmpty { note(found.busy && found.text.isEmpty ? "reading the marked part…" : "No other boards share these words.") }
                    ForEach(Array(found.boards.enumerated()), id: \.element.id) { i, board in
                        Button { model.onZoomPick?(i) } label: {
                            HStack(spacing: unit * 0.014) {
                                Text("\(i + 1)").font(.system(size: unit * 0.024, weight: .bold, design: .rounded)).foregroundStyle(.black)
                                    .frame(width: unit * 0.042, height: unit * 0.042).background(Circle().fill(Self.gold))
                                Text(board.name.replacingOccurrences(of: "-", with: " ")).lineLimit(1).truncationMode(.middle)
                                Spacer(minLength: 0)
                                Text("\(board.pictures)").foregroundStyle(.white.opacity(0.5)).monospacedDigit()
                            }
                            .font(.system(size: unit * 0.026, weight: .medium, design: .rounded)).foregroundStyle(.white)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    head("From the archive (Xanadu)", "quote.opening").padding(.top, unit * 0.012)
                    if let problem = found.problem { note(problem) }
                    else if found.quotes.isEmpty { note(found.busy ? "looking through the archive…" : "Nothing near in the archive.") }
                    ForEach(found.quotes) { quote in
                        VStack(alignment: .leading, spacing: unit * 0.004) {
                            Text("“" + quote.words + "”").font(.system(size: unit * 0.021, design: .serif)).foregroundStyle(.white.opacity(0.92))
                                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                            Text(quote.who + " · " + quote.id + (quote.title.isEmpty ? "" : " · " + quote.title))
                                .font(.system(size: unit * 0.017, weight: .medium, design: .rounded)).foregroundStyle(Self.gold.opacity(0.85)).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text(found.boards.isEmpty ? "say “back” · sano “takaisin”" : "say a number to open a board · “back” returns · sano numero tai “takaisin”")
                        .font(.system(size: unit * 0.019, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, unit * 0.06)
            .padding(.top, unit * 0.13)
            .padding(.bottom, unit * 0.09)
        }
        .transition(.opacity)
    }

    private func head(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: unit * 0.024, weight: .bold, design: .rounded)).foregroundStyle(Self.gold)
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: unit * 0.022, design: .rounded)).foregroundStyle(.white.opacity(0.55))
    }
}
#endif
