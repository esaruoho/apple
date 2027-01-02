// SayTVTrail — SayTV records where you went: from this board, to this marked part, to this quote,
// to this page, to those boards. Every step is one line in a file of the day, and every step says
// which step it came from, so the branches can be read back as a tree (`saytv trail`).
//
// The graph page on the desk (convey present --graph, convey/trail.py) writes its steps in the same file, marked
// "by": "desk", so a thought begun here goes on there and the other way round. A step's number is its line in the
// file, taken while the file is locked. "day" stands on a step that came from another day's file.
//
// The pages you open are also handed to the Xanadu archive (trail_xanadu.py): the passage joins a
// Xanadu trail named after the board you started from, and gets a remark saying which board and
// which marked part led to it. Both stay on this Mac; Xanadu only ever appends.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import Foundation

final class SayTVTrail {
    static var folder: URL {
        if let other = ProcessInfo.processInfo.environment["SAYTV_TRAILS"] { return URL(fileURLWithPath: other) }      // for tests
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("SayTV/trails")
    }
    private let queue = DispatchQueue(label: "saytv.trail")

    private static func today() -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date()) }
    static func file(_ day: String = today()) -> URL { folder.appendingPathComponent(day + ".jsonl") }

    /// One step. `from` is the step it came from (nil: a fresh start). Returns the step's number in today's file.
    @discardableResult
    func add(_ kind: String, from: Int?, _ fields: [String: Any] = [:]) -> Int {
        queue.sync {
            try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            let fd = open(Self.file().path, O_RDWR | O_CREAT | O_APPEND, 0o644)
            let handle = fd >= 0 ? FileHandle(fileDescriptor: fd, closeOnDealloc: true) : nil
            if fd >= 0 { flock(fd, LOCK_EX) }                          // let go of when the file closes
            let old = (try? handle?.readToEnd()) ?? Data()
            let whole = old.isEmpty || old.last == 10
            let id = old.reduce(into: whole ? 1 : 2) { if $1 == 10 { $0 += 1 } }
            var line = fields
            line["id"] = id; line["kind"] = kind
            if let from { line["from"] = from }
            let f = DateFormatter(); f.dateFormat = "HH:mm:ss"; line["at"] = f.string(from: Date())
            guard let data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys, .withoutEscapingSlashes]) else { return id }
            try? handle?.write(contentsOf: (whole ? Data() : Data([10])) + data + Data([10]))
            return id
        }
    }

    /// Today's steps as an indented tree, oldest first.
    static func tree(_ day: String = today()) -> String {
        guard let text = try? String(contentsOf: file(day), encoding: .utf8) else { return "" }
        var steps: [[String: Any]] = []
        for line in text.split(separator: "\n") {
            if let o = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] { steps.append(o) }
        }
        var depth: [Int: Int] = [:]
        var out: [String] = []
        for s in steps {
            guard let id = s["id"] as? Int, let kind = s["kind"] as? String else { continue }
            let d = (s["from"] as? Int).flatMap { depth[$0] }.map { $0 + 1 } ?? 0
            depth[id] = d
            var what = ""
            switch kind {
            case "boards": what = "boards " + (s["deck"] as? String ?? "")
            case "zoom": what = "marked on " + (s["deck"] as? String ?? "") + " picture \(s["picture"] as? Int ?? 0)" + ((s["mark"] as? [Double]).map { " at " + $0.map { String(format: "%.2f", $0) }.joined(separator: ",") } ?? " (whole board)")
            case "read": what = "read: “" + String((s["text"] as? String ?? "").prefix(90)) + "”"
            case "quote": what = "quote " + (s["anchor"] as? String ?? "")
            case "passage": what = "page " + (s["anchor"] as? String ?? "") + ((s["title"] as? String).map { $0.isEmpty ? "" : " · " + $0 } ?? "")
            case "boards-from": what = "on to boards: " + ((s["sets"] as? [String]) ?? []).joined(separator: ", ")
            case "gemini": what = "Gemini: " + String((s["about"] as? String ?? "").prefix(90))
            case "xanadu": what = "kept in Xanadu: " + (s["anchor"] as? String ?? "") + " → trail “" + (s["trail"] as? String ?? "") + "”" + ((s["problem"] as? String).map { " (not kept: " + $0 + ")" } ?? "")
            case "words": what = "said: “" + String((s["words"] as? String ?? "").prefix(90)) + "”"
            case "in": what = "went into " + ((s["names"] as? [String]) ?? []).joined(separator: " › ")
            default: what = kind
            }
            if s["by"] as? String == "desk" { what = "at the desk, " + what }
            out.append((s["at"] as? String ?? "") + "  " + String(repeating: "   ", count: d) + "└ " + what)
        }
        return out.joined(separator: "\n")
    }

    /// Where the desk left off: the last page or board set opened on the graph page, today or yesterday.
    static func desk() -> (id: Int, today: Bool, anchor: String?, deck: String?)? {
        for back in 0...1 {
            guard let date = Calendar.current.date(byAdding: .day, value: -back, to: Date()) else { continue }
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            guard let text = try? String(contentsOf: file(f.string(from: date)), encoding: .utf8) else { continue }
            if let s = lastAtDesk(text.split(separator: "\n").compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }) {
                return (s["id"] as? Int ?? 0, back == 0, s["anchor"] as? String, s["deck"] as? String)
            }
        }
        return nil
    }
    static func lastAtDesk(_ steps: [[String: Any]]) -> [String: Any]? {
        steps.last { $0["by"] as? String == "desk" && ($0["anchor"] is String || $0["deck"] is String) }
    }

    /// Hand a passage to Xanadu: into the named trail, with a remark on where it was reached from. Answers on the main queue.
    func keep(anchor: String, trail: String, note: String, done: @escaping (_ kept: Bool, _ why: String) -> Void) {
        guard let script = Bundle.main.url(forResource: "trail_xanadu", withExtension: "py")?.path else { done(false, "the helper is not in this build"); return }
        DispatchQueue.global(qos: .utility).async {
            let job = Process()
            job.executableURL = URL(fileURLWithPath: "/bin/bash")
            job.arguments = ["-lc", "python3 \"$0\" \"$1\" \"$2\" \"$3\" 2>/dev/null", script, trail, anchor, note]
            let pipe = Pipe()
            job.standardOutput = pipe; job.standardError = FileHandle.nullDevice; job.standardInput = FileHandle.nullDevice
            var kept = false, why = "Xanadu did not answer"
            if (try? job.run()) != nil {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                job.waitUntilExit()
                if let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let e = o["error"] as? String { why = e } else { kept = true; why = "" }
                }
            }
            DispatchQueue.main.async { done(kept, why) }
        }
    }
}
#endif
