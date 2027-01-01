// SayTVDecks — SayTV as a presenter: say "boards zirbes gravity" and the window shows that set of
// whiteboards, one picture at a time; "next" / "back" turn the pages (Mac only).
//
// A deck is any folder of pictures directly inside one of the roots below: the archive's
// whiteboard sets, this repo's whiteboards, and whatever folders are listed, one per line, in
// ~/Library/Application Support/SayTV/decks.txt. Which words open a deck and how a spoken name
// finds its folder is pure logic: SayDeck in SayTVCore.swift.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import SwiftUI
import AppKit

final class SayTVDecks {
    struct Deck { let name: String; let files: [String] }

    static var roots: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var r = [home.appendingPathComponent("work/merlib-dump/articles/boards"),
                 home.appendingPathComponent("work/apple/whiteboards")]
        let extra = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SayTV/decks.txt")
        if let text = try? String(contentsOf: extra, encoding: .utf8) {
            r += text.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
                .map { URL(fileURLWithPath: NSString(string: $0).expandingTildeInPath) }
        }
        return r
    }

    private var folders: [URL] = []
    private var scanned = Date.distantPast

    /// Every folder that could be a deck. Read again after ten minutes, so new boards turn up.
    private func all() -> [URL] {
        if Date().timeIntervalSince(scanned) < 600, !folders.isEmpty { return folders }
        let fm = FileManager.default
        folders = Self.roots.flatMap { root in
            ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? [])
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        }
        scanned = Date()
        return folders
    }

    var count: Int { all().count }

    private static func pictures(in folder: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { ["png", "jpg", "jpeg"].contains(($0 as NSString).pathExtension.lowercased()) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { folder.appendingPathComponent($0).path }
    }

    /// The best decks for what was said, best first, skipping folders with no pictures.
    func find(_ query: String, limit: Int = 1) -> [Deck] {
        let all = all()
        var out: [Deck] = []
        for i in SayDeck.ranked(query, in: all.map(\.lastPathComponent)) {
            let files = Self.pictures(in: all[i])
            if !files.isEmpty { out.append(Deck(name: all[i].lastPathComponent, files: files)) }
            if out.count >= limit { break }
        }
        return out
    }
}

// MARK: 8-bit rooms (convey 8bit)

/// The pixel rooms `convey 8bit` has made. It writes <name>.8bit.png beside whatever it drew from,
/// so they lie all over ~/work: they are looked up in the background and the list is kept in
/// ~/Library/Application Support/SayTV/8bit-index.txt. Rooms made from SayTV go to SayTV/8bit there.
final class SayTVEightBit {
    static let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("SayTV")
    static let home = support.appendingPathComponent("8bit")
    static let index = support.appendingPathComponent("8bit-index.txt")
    static let suffix = ".8bit.png"

    private var files: [String] = []
    private var scanned = Date.distantPast
    private var scanning = false

    init() {
        files = ((try? String(contentsOf: Self.index, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
        rescan()
    }

    var count: Int { current().count }

    /// What a room is called: the file's name, or for "room.8bit.png" the folder it is in.
    static func title(_ path: String) -> String {
        let url = URL(fileURLWithPath: path)
        let stem = String(url.lastPathComponent.dropLast(suffix.count))
        return stem == "room" ? url.deletingLastPathComponent().lastPathComponent : stem
    }

    /// Look through ~/work again (a few seconds, off the main thread), at most every ten minutes.
    func rescan(force: Bool = false) {
        guard !scanning, force || Date().timeIntervalSince(scanned) > 600 else { return }
        scanning = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let find = Process()
            find.executableURL = URL(fileURLWithPath: "/usr/bin/find")
            let root = ProcessInfo.processInfo.environment["SAYTV_8BIT_ROOT"] ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("work").path
            find.arguments = [root, "(", "-name", "node_modules", "-o", "-name", ".git", "-o", "-name", ".stversions", "-o", "-name", "*.app",
                              "-o", "-name", "DerivedData", ")", "-prune", "-o", "-name", "*" + Self.suffix, "-print"]
            let pipe = Pipe()
            find.standardOutput = pipe
            find.standardError = FileHandle.nullDevice
            var found: [String]? = nil
            if (try? find.run()) != nil {
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                find.waitUntilExit()
                found = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.scanning = false
                self.scanned = Date()
                guard let found else { return }
                self.files = found
                try? FileManager.default.createDirectory(at: Self.support, withIntermediateDirectories: true)
                try? found.joined(separator: "\n").write(to: Self.index, atomically: true, encoding: .utf8)
            }
        }
    }

    /// The list from the last look, plus SayTV's own rooms as they are right now; newest first.
    private func current() -> [String] {
        let fm = FileManager.default
        let own = ((try? fm.contentsOfDirectory(atPath: Self.home.path)) ?? []).filter { $0.hasSuffix(Self.suffix) }
            .map { Self.home.appendingPathComponent($0).path }
        func made(_ p: String) -> Date { ((try? fm.attributesOfItem(atPath: p))?[.modificationDate] as? Date) ?? .distantPast }
        return Array(Set(files + own)).filter { fm.fileExists(atPath: $0) }.sorted { made($0) > made($1) }
    }

    /// The rooms whose name fits, best first; with no name, all of them, newest first.
    func find(_ name: String) -> [String] {
        rescan()
        let all = current()
        if SayState.words(name).isEmpty { return all }
        return SayDeck.ranked(name, in: all.map(Self.title)).map { all[$0] }
    }

    /// Have convey draw a new room about a topic. It runs through a login shell, so that `convey`
    /// and the key it needs are found as they are in Terminal. Gives the PNG's path, or why not.
    func make(_ topic: String, done: @escaping (Result<String, SayTVPainter.Unavailable>) -> Void) -> Process {
        let out = Self.home.appendingPathComponent(SayEightBit.slug(topic) + Self.suffix)
        try? FileManager.default.createDirectory(at: Self.home, withIntermediateDirectories: true)
        let job = Process()
        job.executableURL = URL(fileURLWithPath: "/bin/bash")
        let convey = ProcessInfo.processInfo.environment["SAYTV_CONVEY"] ?? "convey"
        job.arguments = ["-lc", "\"$0\" 8bit \"$1\" --out \"$2\" --no-open 2>&1", convey, topic, out.path]
        job.currentDirectoryURL = Self.home
        let pipe = Pipe()
        job.standardOutput = pipe
        job.standardError = pipe
        job.standardInput = FileHandle.nullDevice
        DispatchQueue.global(qos: .userInitiated).async {
            var result: Result<String, SayTVPainter.Unavailable>
            do {
                try? FileManager.default.removeItem(at: out.appendingPathExtension("tmp"))
                let started = Date()
                try job.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                job.waitUntilExit()
                let said = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
                let fresh = ((try? FileManager.default.attributesOfItem(atPath: out.path))?[.modificationDate] as? Date).map { $0 >= started.addingTimeInterval(-2) } ?? false
                if job.terminationStatus == 0, fresh { result = .success(out.path) }
                else if job.terminationReason == .uncaughtSignal { result = .failure(.init(why: "Stopped.")) }
                else { result = .failure(.init(why: "convey 8bit did not make a picture: " + (said.last { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? "no reason given"))) }
            } catch {
                result = .failure(.init(why: "Could not start convey: \(error.localizedDescription)"))
            }
            DispatchQueue.main.async { done(result) }
        }
        return job
    }
}

/// One board, as large as the window allows, and under it which deck and which page.
struct DeckLayer: View {
    let file: String?
    let name: String
    let slide: Int
    let slides: Int
    let unit: CGFloat

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let file, let image = NSImage(contentsOfFile: file) {
                Image(nsImage: image).resizable().scaledToFit()
                    .id(file)
                    .transition(.opacity)
            } else {
                Text("This board could not be read.").foregroundStyle(.white.opacity(0.7))
            }
            HStack(spacing: unit * 0.012) {
                Text(name.replacingOccurrences(of: "-", with: " ")).lineLimit(1).truncationMode(.middle)
                Text("\(slide + 1) / \(slides)").monospacedDigit().foregroundStyle(Color(red: 1.0, green: 0.89, blue: 0.48))
                if slides > 1 { Text(slide + 1 < slides ? "say “next” · sano “seuraava”" : "say “back” · sano “takaisin”").opacity(0.6) }
            }
            .font(.system(size: unit * 0.022, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.vertical, unit * 0.01)
            .padding(.horizontal, unit * 0.02)
            .background(Capsule().fill(Color.black.opacity(0.6)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(unit * 0.035)
        }
    }
}
#endif
