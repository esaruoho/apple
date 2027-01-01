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
    static func archive(_ question: String, k: Int = 6) throws -> [SayZoomFound.Quote] {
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

extension SayTVZoom {
    /// LaTeX in a page becomes readable signs ($r \\leq a$ → r ≤ a), with the repo's one Swift converter.
    static func plain(_ text: String) -> String {
        guard text.contains("$") || text.contains("\\(") || text.contains("\\[") else { return text }
        return MarkdownAttributed.inline(text, font: .systemFont(ofSize: 12), color: .white, codeC: .white, codeBG: .clear).string
    }

    /// The end of the text before a passage: about three sentences, starting at a sentence.
    static func lead(_ text: String) -> String {
        guard text.count > 460 else { return text }
        let cut = String(text.suffix(460))
        if let dot = cut.range(of: ". ") { return String(cut[dot.upperBound...]) }
        return cut
    }

    /// The start of the text after a passage, ending at a sentence.
    static func tail(_ text: String) -> String {
        guard text.count > 620 else { return text }
        let cut = String(text.prefix(620))
        if let dot = cut.range(of: ". ", options: .backwards) { return String(cut[..<dot.lowerBound]) + "." }
        return cut
    }

    /// One passage whole, with the ways on from it: Xanadu's passage() and look() in one run of python.
    static func passage(_ id: String) throws -> SayPassage {
        let env = ProcessInfo.processInfo.environment
        let script = env["SAYTV_XANADU"] ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("work/xanadu/mentors/xanadu_mcp.py").path
        guard FileManager.default.fileExists(atPath: script) else { throw SayTVPainter.Unavailable(why: "The Xanadu archive is not on this Mac.") }
        let code = """
        import sys, json
        sys.path.insert(0, sys.argv[1])
        import xanadu_mcp as x
        a, out = sys.argv[2], {}
        for key, name, args in (('passage', 'passage', {'anchor': a}), ('rows', 'look', {'cell': 'q:' + a}), ('near', 'look', {'cell': 'q:' + a, 'way': 'near', 'k': 5})):
            try: out[key] = x.call(name, args)
            except Exception as e: out[key] = None
        sys.stdout.write(json.dumps(out))
        """
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/bin/bash")
        job.arguments = ["-lc", "python3 -c \"$0\" \"$1\" \"$2\" 2>/dev/null", code, (script as NSString).deletingLastPathComponent, id]
        let pipe = Pipe()
        job.standardOutput = pipe
        job.standardError = FileHandle.nullDevice
        job.standardInput = FileHandle.nullDevice
        try job.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        job.waitUntilExit()
        guard let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let p = all["passage"] as? [String: Any] else {
            throw SayTVPainter.Unavailable(why: "The Xanadu archive did not give that passage.")
        }
        var out = SayPassage(id: id)
        out.who = p["who"] as? String ?? ""
        out.title = p["title"] as? String ?? ""
        out.words = plain(p["words"] as? String ?? "")
        out.source = p["source"] as? String ?? ""
        let stands = p["stands_in"] as? [[String: Any]] ?? []
        if let first = stands.first(where: { $0["original"] as? Bool == true }) ?? stands.first {
            out.before = lead(plain(first["before"] as? String ?? ""))
            out.after = tail(plain(first["after"] as? String ?? ""))
            if out.words.hasSuffix("."), out.after.hasPrefix(".") { out.after.removeFirst() }
        }
        out.places = stands.map { s in
            let lines = (s["lines"] as? [Int]) ?? []
            let where_ = lines.count == 2 ? (lines[0] == lines[1] ? " · line \(lines[0])" : " · lines \(lines[0])–\(lines[1])") : ""
            let kind = (s["original"] as? Bool == true ? "original " : "") + (s["kind"] as? String ?? "text")
            return kind + " · " + ((s["file"] as? String ?? "") as NSString).lastPathComponent + where_
        }
        out.remarks = (p["remarks"] as? [[String: Any]] ?? []).compactMap { r in
            (r["text"] as? String).map { ((r["by"] as? String ?? r["mentor"] as? String).map { $0 + ": " } ?? "") + $0 }
        }
        func anchor(_ cell: Any?) -> String? {          // "q:Feynman-1055" → "Feynman-1055"
            guard let c = cell as? String, c.hasPrefix("q:") else { return nil }
            return String(c.dropFirst(2).prefix { $0 != "@" })
        }
        if let rows = (all["rows"] as? [String: Any])?["rows"] as? [[String: Any]], let ledger = rows.first(where: { $0["way"] as? String == "ledger" }) {
            out.previous = anchor(ledger["before"]); out.next = anchor(ledger["after"])
            out.at = ledger["at"] as? Int ?? 0; out.of = ledger["of"] as? Int ?? 0
        }
        for cell in ((all["near"] as? [String: Any])?["row"] as? [[String: Any]] ?? []) {
            guard let other = anchor(cell["cell"]), other != id, let text = cell["text"] as? String else { continue }
            let name = cell["name"] as? String ?? ""
            let title = name.hasPrefix(other + ": ") ? String(name.dropFirst(other.count + 2)) : name
            out.near.append(.init(id: other, who: String(other.prefix { $0 != "-" }), title: title, words: text))
        }
        out.busy = false
        return out
    }
}

/// One passage whole: its words where they stand on the page, where that is, and the ways on.
struct PassageLayer: View {
    let passage: SayPassage
    let unit: CGFloat
    let model: SayTVModel

    private static let gold = Color(red: 1.0, green: 0.89, blue: 0.48)

    var body: some View {
        ZStack {
            Color.black.opacity(0.985).ignoresSafeArea()
            VStack(alignment: .leading, spacing: unit * 0.018) {
                HStack(alignment: .firstTextBaseline, spacing: unit * 0.014) {
                    Text(passage.who).font(.system(size: unit * 0.04, weight: .bold, design: .rounded)).foregroundStyle(Self.gold)
                    Text(passage.id + (passage.title.isEmpty ? "" : " · " + passage.title))
                        .font(.system(size: unit * 0.024, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                    Spacer(minLength: 0)
                    Button { model.onPassage?(nil) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: unit * 0.034)).foregroundStyle(.white.opacity(0.5)) }
                        .buttonStyle(.plain)
                }
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: unit * 0.02) {
                        page
                        if let problem = passage.problem { small(problem) }
                        else if passage.busy { small("reading the page around it…") }
                        if !passage.source.isEmpty { small(passage.source) }
                        if !passage.places.isEmpty {
                            head("Where these words stand")
                            ForEach(passage.places, id: \.self) { small($0) }
                        }
                        if !passage.remarks.isEmpty {
                            head("Remarks")
                            ForEach(passage.remarks, id: \.self) { small($0) }
                        }
                        if !passage.near.isEmpty {
                            head("Similar wording elsewhere (a hint from the computer, not a claim)")
                            ForEach(passage.near) { other in
                                Button { model.onPassage?(other.id) } label: {
                                    nearLine(other)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(spacing: unit * 0.02) {
                    if let previous = passage.previous { walk("← " + previous, previous) }
                    if passage.of > 0 {
                        Text("\(passage.at) of \(passage.of) in the \(passage.who) ledger").foregroundStyle(.white.opacity(0.55)).monospacedDigit()
                    }
                    if let next = passage.next { walk(next + " →", next) }
                    Spacer(minLength: 0)
                    Text(place + "← → the found quotes · ↑ ↓ the ledger · esc returns").foregroundStyle(.white.opacity(0.45))
                }
                .font(.system(size: unit * 0.019, weight: .medium, design: .rounded))
            }
            .padding(.horizontal, unit * 0.09)
            .padding(.top, unit * 0.12)
            .padding(.bottom, unit * 0.085)
        }
        .transition(.opacity)
    }

    /// "quote 2 of 6 · " when this passage is one of the found ones.
    private var place: String {
        guard let quotes = model.zoom?.quotes, let i = quotes.firstIndex(where: { $0.id == passage.id }) else { return "" }
        return "quote \(i + 1) of \(quotes.count) · "
    }

    /// The words in white, the page before and after them dimmed.
    private var page: some View {
        let before = Text(passage.before.isEmpty ? "" : "…" + passage.before + " ").foregroundColor(.white.opacity(0.42))
        let words = Text(passage.words).foregroundColor(.white).fontWeight(.medium)
        let after = Text(passage.after.isEmpty ? "" : passage.after + "…").foregroundColor(.white.opacity(0.42))
        return (before + words + after)
            .font(.system(size: unit * 0.027, design: .serif)).lineSpacing(unit * 0.007)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func nearLine(_ other: SayZoomFound.Quote) -> some View {
        let id = Text(other.id + "  ").foregroundColor(Self.gold.opacity(0.9)).fontWeight(.semibold)
        let words = Text("“" + other.words + "”").foregroundColor(.white.opacity(0.8))
        return (id + words)
            .font(.system(size: unit * 0.02, design: .rounded)).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }

    private func walk(_ label: String, _ id: String) -> some View {
        Button { model.onPassage?(id) } label: {
            Text(label).foregroundStyle(.black).padding(.vertical, unit * 0.007).padding(.horizontal, unit * 0.016).background(Capsule().fill(Self.gold))
        }
        .buttonStyle(.plain)
    }
    private func head(_ title: String) -> some View {
        Text(title).font(.system(size: unit * 0.021, weight: .bold, design: .rounded)).foregroundStyle(Self.gold).padding(.top, unit * 0.008)
    }
    private func small(_ text: String) -> some View {
        Text(text).font(.system(size: unit * 0.019, design: .rounded)).foregroundStyle(.white.opacity(0.6)).fixedSize(horizontal: false, vertical: true)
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
                marked.frame(width: unit * 0.62)
                VStack(alignment: .leading, spacing: unit * 0.016) {
                    head("From the archive (Xanadu)", "quote.opening")
                    ScrollView(showsIndicators: false) { finds }
                    Text(footer).font(.system(size: unit * 0.019, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.5))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, unit * 0.06)
            .padding(.top, unit * 0.13)
            .padding(.bottom, unit * 0.09)
        }
        .transition(.opacity)
    }

    private var footer: String {
        let boards = found.boards.isEmpty ? "" : "say a number to open a board · "
        let quotes = found.quotes.isEmpty ? "" : "click a quote, or say “quote one”, to read it whole · "
        return boards + quotes + "esc or “back” returns to the board"
    }

    /// Left: the marked part, and under it the other board sets.
    private var marked: some View {
        VStack(alignment: .leading, spacing: unit * 0.014) {
            if let crop = found.crop {
                Image(decorative: crop, scale: 1).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: unit * 0.012))
                    .overlay(RoundedRectangle(cornerRadius: unit * 0.012).stroke(Self.gold, lineWidth: max(2, unit * 0.004)))
                    .frame(maxHeight: unit * 0.3, alignment: .topLeading)
            }
            if !found.text.isEmpty {
                Text("looked for: " + SayZoom.keywords(found.text).prefix(12).joined(separator: " · "))
                    .font(.system(size: unit * 0.018, design: .rounded)).foregroundStyle(.white.opacity(0.5)).lineLimit(2)
            }
            Spacer(minLength: 0)
            head("More boards", "rectangle.stack")
            if found.boards.isEmpty { note(found.busy && found.text.isEmpty ? "reading the marked part…" : "No other boards share these words.") }
            ForEach(Array(found.boards.enumerated()), id: \.element.id) { i, board in boardRow(i, board) }
        }
    }

    /// Right: the quotations, which are the point of it.
    private var finds: some View {
        VStack(alignment: .leading, spacing: unit * 0.022) {
            if let problem = found.problem { note(problem) }
            else if found.quotes.isEmpty { note(found.busy ? "looking through the archive…" : "Nothing near in the archive.") }
            ForEach(Array(found.quotes.enumerated()), id: \.element.id) { i, quote in quoteRow(i, quote) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func boardRow(_ i: Int, _ board: SayZoomFound.Board) -> some View {
        Button { model.onZoomPick?(i) } label: {
            HStack(spacing: unit * 0.014) {
                Text("\(i + 1)").font(.system(size: unit * 0.02, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(width: unit * 0.034, height: unit * 0.034).background(Circle().fill(Self.gold))
                Text(board.name.replacingOccurrences(of: "-", with: " ")).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Text("\(board.pictures)").foregroundStyle(.white.opacity(0.5)).monospacedDigit()
            }
            .font(.system(size: unit * 0.022, weight: .medium, design: .rounded)).foregroundStyle(.white)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func quoteRow(_ i: Int, _ quote: SayZoomFound.Quote) -> some View {
        let by = "quote \(i + 1) · " + quote.who + " · " + quote.id + (quote.title.isEmpty ? "" : " · " + quote.title) + "  ›"
        return Button { model.onPassage?(quote.id) } label: {
            VStack(alignment: .leading, spacing: unit * 0.004) {
                Text("“" + quote.words + "”").font(.system(size: unit * 0.024, design: .serif)).foregroundStyle(.white.opacity(0.92))
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(by).font(.system(size: unit * 0.017, weight: .medium, design: .rounded)).foregroundStyle(Self.gold.opacity(0.85))
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func head(_ title: String, _ symbol: String) -> some View {
        Label(title, systemImage: symbol).font(.system(size: unit * 0.024, weight: .bold, design: .rounded)).foregroundStyle(Self.gold)
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: unit * 0.022, design: .rounded)).foregroundStyle(.white.opacity(0.55))
    }
}
#endif
