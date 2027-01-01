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

/// The Xanadu MCP server, kept running beside SayTV so that an answer takes a moment, not ten seconds
/// (it loads the archive once). It speaks JSON-RPC, one message a line, over its stdin and stdout, on
/// this Mac only. It ends when SayTV ends.
final class XanaduServer {
    static let shared = XanaduServer()
    private let queue = DispatchQueue(label: "saytv.xanadu")
    private var job: Process?
    private var input: FileHandle?
    private var output: FileHandle?
    private var buffer = Data()
    private var next = 0

    private var script: String {
        ProcessInfo.processInfo.environment["SAYTV_XANADU"] ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("work/xanadu/mentors/xanadu_mcp.py").path
    }
    var exists: Bool { FileManager.default.fileExists(atPath: script) }

    /// Start it and make it load the archive now, so the first zoom is quick too.
    func warm() { queue.async { _ = try? self.ask("who", [:]) } }

    func stop() { job?.terminate() }

    private func start() throws {
        if let job, job.isRunning { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = ["-lc", "exec python3 \"$0\"", script]       // a login shell: the python Terminal uses
        let stdin = Pipe(), stdout = Pipe()
        p.standardInput = stdin
        p.standardOutput = stdout
        p.standardError = FileHandle.nullDevice
        try p.run()
        job = p; input = stdin.fileHandleForWriting; output = stdout.fileHandleForReading; buffer = Data()
    }

    private func line() -> Data? {
        while true {
            if let nl = buffer.firstIndex(of: 10) {
                let one = buffer.subdata(in: buffer.startIndex..<nl)
                buffer.removeSubrange(buffer.startIndex...nl)
                return one
            }
            guard let more = output?.availableData, !more.isEmpty else { return nil }
            buffer.append(more)
        }
    }

    /// One tool of the server (ask, passage, look…), its answer as parsed JSON. Call from any thread but the main one.
    func call(_ tool: String, _ args: [String: Any]) throws -> Any {
        try queue.sync { try ask(tool, args) }
    }

    private func ask(_ tool: String, _ args: [String: Any]) throws -> Any {
        guard exists else { throw SayTVPainter.Unavailable(why: "The Xanadu archive is not on this Mac.") }
        try start()
        next += 1
        let message: [String: Any] = ["jsonrpc": "2.0", "id": next, "method": "tools/call", "params": ["name": tool, "arguments": args]]
        var data = try JSONSerialization.data(withJSONObject: message)
        data.append(10)
        input?.write(data)
        while let reply = line() {
            guard let object = try? JSONSerialization.jsonObject(with: reply) as? [String: Any], object["id"] as? Int == next else { continue }
            guard let result = object["result"] as? [String: Any], result["isError"] as? Bool != true,
                  let text = ((result["content"] as? [[String: Any]])?.first?["text"] as? String)?.data(using: .utf8),
                  let parsed = try? JSONSerialization.jsonObject(with: text) else {
                throw SayTVPainter.Unavailable(why: "The Xanadu archive could not answer that.")
            }
            return parsed
        }
        job = nil
        throw SayTVPainter.Unavailable(why: "The Xanadu archive stopped answering.")
    }
}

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
        guard let rows = try XanaduServer.shared.call("ask", ["question": question, "k": k]) as? [[String: Any]] else {
            throw SayTVPainter.Unavailable(why: "The Xanadu archive did not answer.")
        }
        return rows.compactMap { r in
            guard let id = r["id"] as? String, let words = r["words"] as? String else { return nil }
            return .init(id: id, who: r["who"] as? String ?? "", title: plain(r["title"] as? String ?? ""), words: plain(words))
        }
    }

    /// Gemini reads the marked part, the archive is asked its questions, Gemini chooses (zoom_gemini.py).
    static func gemini(_ text: String, crop: CGImage?) throws -> (about: String, quotes: [SayZoomFound.Quote]) {
        guard let script = Bundle.main.url(forResource: "zoom_gemini", withExtension: "py")?.path else {
            throw SayTVPainter.Unavailable(why: "The Gemini helper is not in this build of SayTV.")
        }
        var picture = ""
        if let crop, let png = NSBitmapImageRep(cgImage: crop).representation(using: .png, properties: [:]) {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("saytv-zoom-\(UUID().uuidString).png")
            if (try? png.write(to: file)) != nil { picture = file.path }
        }
        defer { if !picture.isEmpty { try? FileManager.default.removeItem(atPath: picture) } }
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/bin/bash")
        job.arguments = ["-lc", "python3 \"$0\" \"$1\" \"$2\" 2>/dev/null", script, text, picture]
        let pipe = Pipe()
        job.standardOutput = pipe
        job.standardError = FileHandle.nullDevice
        job.standardInput = FileHandle.nullDevice
        try job.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        job.waitUntilExit()
        guard let all = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw SayTVPainter.Unavailable(why: "Gemini did not answer.") }
        if let error = all["error"] as? String { throw SayTVPainter.Unavailable(why: "Gemini: " + error) }
        let quotes: [SayZoomFound.Quote] = (all["quotes"] as? [[String: Any]] ?? []).compactMap { r in
            guard let id = r["id"] as? String, let words = r["words"] as? String else { return nil }
            return .init(id: id, who: r["who"] as? String ?? "", title: plain(r["title"] as? String ?? ""), words: plain(words), why: r["why"] as? String ?? "")
        }
        return (all["about"] as? String ?? "", quotes)
    }
}

extension SayTVZoom {
    /// LaTeX in a page becomes readable signs ($r \\leq a$ → r ≤ a), with the repo's one Swift converter.
    static func plain(_ raw: String) -> String {
        // Xanadu's ask() cuts a long passage short and says so; on screen that is just "…" (the page view has it all).
        var text = raw
        if let cut = text.range(of: "[...cut", options: .backwards) ?? text.range(of: "[…cut", options: .backwards) {
            text = text[..<cut.lowerBound].trimmingCharacters(in: .whitespaces) + "…"
        }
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
        guard let p = try XanaduServer.shared.call("passage", ["anchor": id]) as? [String: Any] else {
            throw SayTVPainter.Unavailable(why: "The Xanadu archive did not give that passage.")
        }
        var all: [String: Any] = [:]
        all["rows"] = try? XanaduServer.shared.call("look", ["cell": "q:" + id])
        all["near"] = try? XanaduServer.shared.call("look", ["cell": "q:" + id, "way": "near", "k": 5])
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
                if !passage.boards.isEmpty { boards }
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

    /// Whiteboards to go on to from here: this person's, and those about these words. Always in view.
    private var boards: some View {
        VStack(alignment: .leading, spacing: unit * 0.008) {
            Label("Whiteboards from here (click, or say the number)", systemImage: "rectangle.stack")
                .font(.system(size: unit * 0.019, weight: .bold, design: .rounded)).foregroundStyle(Self.gold)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: unit * 0.012) {
                    ForEach(Array(passage.boards.enumerated()), id: \.element.id) { i, board in boardChip(i, board) }
                }
            }
        }
    }

    private func boardChip(_ i: Int, _ board: SayZoomFound.Board) -> some View {
        Button { model.onPassageBoard?(i) } label: {
            HStack(spacing: unit * 0.008) {
                Text("\(i + 1)").font(.system(size: unit * 0.016, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(width: unit * 0.026, height: unit * 0.026).background(Circle().fill(Self.gold))
                Text(board.name.replacingOccurrences(of: "-", with: " ")).lineLimit(1)
                Text("\(board.pictures)").foregroundStyle(.white.opacity(0.45)).monospacedDigit()
            }
            .font(.system(size: unit * 0.019, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.92))
            .padding(.vertical, unit * 0.006).padding(.horizontal, unit * 0.012)
            .overlay(Capsule().stroke(Self.gold.opacity(0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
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

/// What zoom found: one quotation at a time, large enough to read across the room. The marked
/// part is small at the top left, the other board sets small at the bottom left.
struct ZoomLayer: View {
    let found: SayZoomFound
    let unit: CGFloat
    let model: SayTVModel

    private static let gold = Color(red: 1.0, green: 0.89, blue: 0.48)

    var body: some View {
        ZStack {
            Color.black.opacity(0.992).ignoresSafeArea()
            GeometryReader { geo in
                let gap = unit * 0.04
                let side = max(unit * 0.38, geo.size.width * 0.27)
                HStack(alignment: .top, spacing: gap) {
                    reading(width: geo.size.width - side - gap)       // left and middle: the marked part and the quote
                    aside.frame(width: side)                           // the last third: the other boards
                }
            }
            .padding(.horizontal, unit * 0.07)
            .padding(.top, unit * 0.11)
            .padding(.bottom, unit * 0.085)
        }
        .transition(.opacity)
    }

    /// The marked part at a size worked out from its own shape (so it never moves), then the quote.
    private func reading(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: unit * 0.014) {
            if let crop = found.crop, crop.height > 0 {
                let shape = CGFloat(crop.width) / CGFloat(crop.height)
                let high = min(width / shape, unit * 0.36)
                Image(decorative: crop, scale: 1).resizable()
                    .frame(width: high * shape, height: high)
                    .clipShape(RoundedRectangle(cornerRadius: unit * 0.008))
                    .overlay(RoundedRectangle(cornerRadius: unit * 0.008).stroke(Self.gold, lineWidth: max(1.5, unit * 0.003)))
            }
            if !found.about.isEmpty {
                Text(found.about).font(.system(size: unit * 0.02, design: .rounded)).foregroundStyle(.white.opacity(0.8))
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            } else if !found.text.isEmpty {
                note("looked for: " + SayZoom.keywords(found.text).prefix(12).joined(separator: " · "))
            }
            quote.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: width, alignment: .topLeading)
    }

    /// The last third: close and Gemini, the other board sets, and at the bottom which quote this is.
    private var aside: some View {
        VStack(alignment: .leading, spacing: unit * 0.012) {
            HStack(spacing: unit * 0.014) {
                Button { model.onGemini?() } label: {
                    Label(found.asking ? "Gemini is reading…" : (found.about.isEmpty ? "ask Gemini" : "Gemini chose these"), systemImage: "sparkles")
                        .font(.system(size: unit * 0.019, weight: .semibold, design: .rounded)).foregroundStyle(Self.gold)
                        .padding(.vertical, unit * 0.007).padding(.horizontal, unit * 0.014)
                        .overlay(Capsule().stroke(Self.gold.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain).disabled(found.asking).fixedSize()
                .help("Sends the marked part, its words and the candidate passages to Google's Gemini. The quotations still come from the archive.")
                Spacer(minLength: 0)
                Button { model.onZoomClose?() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: unit * 0.034)).foregroundStyle(.white.opacity(0.55)) }
                    .buttonStyle(.plain).help("Back to the board (esc)")
            }
            .padding(.bottom, unit * 0.012)
            if !found.boards.isEmpty {
                Label("More boards", systemImage: "rectangle.stack").font(.system(size: unit * 0.02, weight: .bold, design: .rounded)).foregroundStyle(Self.gold)
            }
            ForEach(Array(found.boards.enumerated()), id: \.element.id) { i, board in boardRow(i, board) }
            Spacer(minLength: 0)
            if found.quotes.count > 1 {
                columnPicker.frame(maxWidth: .infinity, alignment: .trailing)
                stepper.frame(maxWidth: .infinity, alignment: .trailing)
            }
            note("← → next quote · ↩ or click: the page around it · esc: back to the board")
                .frame(maxWidth: .infinity, alignment: .trailing).multilineTextAlignment(.trailing)
        }
    }

    @ViewBuilder private var quote: some View {
        if found.quotes.indices.contains(found.at) {
            let cols = max(1, min(model.zoomColumns, found.quotes.count))
            if cols == 1 {
                quoteButton(found.quotes[found.at])
            } else {
                let first = (found.at / cols) * cols          // the page of columns the current quote is on
                HStack(alignment: .top, spacing: unit * 0.03) {
                    ForEach(0..<cols, id: \.self) { c in
                        if found.quotes.indices.contains(first + c) {
                            column(found.quotes[first + c], number: first + c + 1, current: first + c == found.at, cols: cols)
                        } else {
                            Color.clear.frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        } else if let problem = found.problem {
            big(problem)
        } else {
            big(found.busy ? (found.text.isEmpty ? "reading the marked part…" : "looking through the archive…") : "Nothing near in the archive.")
        }
    }

    /// One quote of several side by side. The current one (↩ opens its page) has the gold line over it.
    private func column(_ q: SayZoomFound.Quote, number: Int, current: Bool, cols: Int) -> some View {
        Button { model.onPassage?(q.id) } label: {
            VStack(alignment: .leading, spacing: unit * 0.012) {
                Rectangle().fill(current ? Self.gold : Color.white.opacity(0.18)).frame(height: max(2, unit * (current ? 0.005 : 0.002)))
                Text("\(number) · " + q.who + " · " + q.id)
                    .font(.system(size: unit * 0.019, weight: .bold, design: .rounded)).foregroundStyle(Self.gold).lineLimit(1)
                Text("“" + q.words + "”")
                    .font(.system(size: unit * (cols == 2 ? 0.031 : 0.025), design: .serif)).foregroundStyle(.white.opacity(current ? 1 : 0.86))
                    .lineSpacing(unit * 0.005).minimumScaleFactor(0.45)
                    .multilineTextAlignment(.leading)
                if !q.title.isEmpty {
                    Text(q.title).font(.system(size: unit * 0.017, weight: .medium, design: .rounded)).foregroundStyle(Self.gold.opacity(0.8))
                        .multilineTextAlignment(.leading).lineLimit(3)
                }
                if !q.why.isEmpty {
                    Text("Gemini: " + q.why).font(.system(size: unit * 0.016, design: .rounded)).foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.leading).lineLimit(4)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 1 · 2 · 3: how many quotes side by side.
    private var columnPicker: some View {
        HStack(spacing: unit * 0.008) {
            Image(systemName: "rectangle.split.3x1").font(.system(size: unit * 0.02)).foregroundStyle(.white.opacity(0.5))
            ForEach(1...3, id: \.self) { n in
                Button { model.zoomColumns = n } label: {
                    Text("\(n)").font(.system(size: unit * 0.018, weight: .bold, design: .rounded))
                        .foregroundStyle(model.zoomColumns == n ? .black : .white.opacity(0.8))
                        .frame(width: unit * 0.032, height: unit * 0.032)
                        .background(Circle().fill(model.zoomColumns == n ? Self.gold : Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
        }
        .help("How many quotes side by side. Say “three columns”.")
    }

    private func quoteButton(_ q: SayZoomFound.Quote) -> some View {
        Button { model.onPassage?(q.id) } label: {
            VStack(alignment: .leading, spacing: unit * 0.018) {
                Text("“" + q.words + "”")
                    .font(.system(size: unit * 0.042, design: .serif)).foregroundStyle(.white)
                    .lineSpacing(unit * 0.008).minimumScaleFactor(0.4)
                    .multilineTextAlignment(.leading)
                Text(q.who + " · " + q.id + (q.title.isEmpty ? "" : " · " + q.title))
                    .font(.system(size: unit * 0.024, weight: .semibold, design: .rounded)).foregroundStyle(Self.gold)
                    .multilineTextAlignment(.leading)
                if !q.why.isEmpty {
                    Text("Gemini: " + q.why).font(.system(size: unit * 0.021, design: .rounded)).foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(q.id)
    }

    private var stepper: some View {
        HStack(spacing: unit * 0.014) {
            step("chevron.left", -1)
            Text("\(found.at + 1) / \(found.quotes.count)").font(.system(size: unit * 0.03, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Self.gold)
            step("chevron.right", 1)
        }
    }

    private func step(_ symbol: String, _ by: Int) -> some View {
        Button { model.onZoomStep?(by) } label: {
            Image(systemName: symbol).font(.system(size: unit * 0.026, weight: .bold)).foregroundStyle(.black)
                .frame(width: unit * 0.045, height: unit * 0.045).background(Circle().fill(Self.gold))
        }
        .buttonStyle(.plain)
    }

    private func boardRow(_ i: Int, _ board: SayZoomFound.Board) -> some View {
        Button { model.onZoomPick?(i) } label: {
            HStack(alignment: .top, spacing: unit * 0.01) {
                Text("\(i + 1)").font(.system(size: unit * 0.016, weight: .bold, design: .rounded)).foregroundStyle(.black)
                    .frame(width: unit * 0.026, height: unit * 0.026).background(Circle().fill(Self.gold))
                Text(board.name.replacingOccurrences(of: "-", with: " ")).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text("\(board.pictures)").foregroundStyle(.white.opacity(0.45)).monospacedDigit()
            }
            .font(.system(size: unit * 0.019, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func big(_ text: String) -> some View {
        Text(text).font(.system(size: unit * 0.034, design: .rounded)).foregroundStyle(.white.opacity(0.55))
    }
    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: unit * 0.018, design: .rounded)).foregroundStyle(.white.opacity(0.5)).lineLimit(2)
    }
}
#endif
