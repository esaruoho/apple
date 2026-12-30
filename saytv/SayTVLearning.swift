// SayTVLearning — SayTV notices what it got wrong, writes it down, and gets better.
//
//   1. NOTICE   a Finnish word it cannot translate, a picture that failed, a "piirrä" it misheard,
//               the Mini not answering: each becomes one line in misses.jsonl.
//   2. ASK      an untranslatable sentence goes to Apple's PCC model on the Mini (bin/saytv-understand).
//   3. REMEMBER the answer is kept in learned.json, sentence and single words, so next time it is
//               instant and works offline. An answer that comes too late for this picture still counts.
//   4. RETRY    what could not be answered waits and is asked again later, three times at most;
//               after that `saytv learn` lists it for a person, who settles it with `saytv fix`.
//
// A person's fix always beats a learned answer. Both files are plain text in
// ~/Library/Application Support/SayTV/.
//
// FEATURE-CARD >> features/saytv.feature
import Foundation
import NaturalLanguage

struct SayTVLearned: Codable, Equatable {
    var sentences: [String: String] = [:]      // from PCC
    var words: [String: String] = [:]          // from PCC
    var drawWords: [String] = []               // mishearings of "piirrä", learned from you saying it again
    var fixes: [String: String] = [:]          // from a person (`saytv fix`), sentence or word: these win
    var waiting: [String: Int] = [:]           // not answered yet → how often it was asked
}

final class SayTVMemory {
    static let maxAsks = 3
    static let maxMissLines = 500
    let folder: URL
    private(set) var learned = SayTVLearned()
    private var learnedFile: URL { folder.appendingPathComponent("learned.json") }
    var missFile: URL { folder.appendingPathComponent("misses.jsonl") }

    init(folder: URL? = nil) {
        self.folder = folder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SayTV")
        try? FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: learnedFile) {
            if let l = try? JSONDecoder().decode(SayTVLearned.self, from: data) { learned = l } else {
                // Never write over a file that does not read (a typing mistake in a hand edit): set it aside.
                let aside = self.folder.appendingPathComponent("learned-unreadable-\(Int(Date().timeIntervalSince1970)).json")
                try? FileManager.default.moveItem(at: learnedFile, to: aside)
                miss("memory-unreadable", aside.lastPathComponent)
            }
        }
        publish()
    }

    private func publish() {
        SayState.learnedWords = learned.words.merging(learned.fixes.filter { !$0.key.contains(" ") }) { _, fix in fix }
        SayState.learnedDrawWords = Set(learned.drawWords)
    }

    private func save() {
        publish()
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if let data = try? e.encode(learned) { try? data.write(to: learnedFile, options: .atomic) }
    }

    static func key(_ sentence: String) -> String { SayState.words(sentence).joined(separator: " ") }

    // MARK: 1. notice

    func miss(_ kind: String, _ text: String, _ detail: String = "") {
        let entry = ["at": ISO8601DateFormatter().string(from: Date()), "kind": kind, "text": text, "detail": detail]
        guard let data = try? JSONSerialization.data(withJSONObject: entry, options: [.sortedKeys, .withoutEscapingSlashes]),
              let line = String(data: data, encoding: .utf8) else { return }
        var lines = missLines()
        lines.append(line)
        try? (lines.suffix(Self.maxMissLines).joined(separator: "\n") + "\n").write(to: missFile, atomically: true, encoding: .utf8)
    }

    func missLines() -> [String] {
        ((try? String(contentsOf: missFile, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    /// Finnish or English? Decides whether an unknown word is a gap or simply an English word.
    static func looksFinnish(_ sentence: String) -> Bool {
        if sentence.lowercased().contains(where: { "äö".contains($0) }) { return true }
        if SayState.englishPrompt(sentence).changed { return true }
        let r = NLLanguageRecognizer()
        r.languageConstraints = [.finnish, .english]
        r.processString(sentence)
        return r.dominantLanguage == .finnish
    }

    enum Reading: Equatable { case ready(String), needsHelp(best: String, unknown: [String]) }

    /// What to draw, in English: a fix, a remembered sentence, the word list, or "I need help with this".
    func read(_ prompt: String) -> Reading {
        let k = Self.key(prompt)
        if let known = learned.fixes[k] ?? learned.sentences[k] { return .ready(known) }
        let list = SayState.englishPrompt(prompt)
        if list.unknown.isEmpty || !Self.looksFinnish(prompt) { return .ready(list.text) }
        return .needsHelp(best: list.text, unknown: list.unknown)
    }

    // MARK: 3. remember

    struct Answer: Codable { struct Word: Codable { var finnish: String; var english: String }
        var english: String; var words: [Word] }

    /// Keep an answer. Only words that were really said and that SayTV did not know are taken,
    /// so an answer cannot overwrite what already works. Returns the words that are new.
    @discardableResult
    func remember(_ prompt: String, _ answer: Answer) -> [String] {
        let k = Self.key(prompt)
        let unknown = Set(SayState.englishPrompt(prompt).unknown)
        var new: [String] = []
        for w in answer.words {
            let f = w.finnish.lowercased(), e = w.english.trimmingCharacters(in: .whitespaces)
            guard unknown.contains(f), !e.isEmpty, e.count <= 40, e.lowercased() != f, learned.words[f] == nil else { continue }
            learned.words[f] = e
            new.append(f)
        }
        learned.sentences[k] = answer.english
        learned.waiting[k] = nil
        save()
        return new
    }

    func couldNotAsk(_ prompt: String) { learned.waiting[Self.key(prompt), default: 0] += 1; save() }

    /// Sentences worth asking again. The ones asked `maxAsks` times are left for a person.
    var toRetry: [String] { learned.waiting.filter { $0.value < Self.maxAsks }.keys.sorted() }

    func fix(_ from: String, _ to: String) {
        let k = Self.key(from)
        guard !k.isEmpty, !to.isEmpty else { return }
        learned.fixes[k] = to
        learned.waiting[k] = nil
        save()
    }

    @discardableResult
    func forget(_ what: String) -> Bool {
        let k = Self.key(what), before = learned
        learned.fixes[k] = nil; learned.sentences[k] = nil; learned.words[k] = nil; learned.waiting[k] = nil
        learned.drawWords.removeAll { $0 == k }
        save()
        return learned != before
    }

    // MARK: "piirrä" misheard: you say it again, and the first try explains itself

    private var nearMiss: (word: String, rest: String, at: Date)?

    /// A finished sentence that meant nothing. Only one that starts ALMOST like "piirrä" or "draw" is
    /// noted; ordinary talk in the room is never written down.
    func notUnderstood(_ text: String, now: Date = Date()) {
        let w = SayState.words(text)
        guard w.count >= 2, let first = w.first, first.count >= 4,
              ["piirrä", "draw"].contains(where: { Self.distance(first, $0) <= ($0.count > 4 ? 2 : 1) }) else { return }
        nearMiss = (first, w.dropFirst().joined(separator: " "), now)
        miss("maybe-draw", text)
    }

    /// A picture request that did work. If the same picture was asked for just before with a word
    /// SayTV did not know, that word means "piirrä" too. Returns it.
    func drew(_ prompt: String, now: Date = Date()) -> String? {
        defer { nearMiss = nil }
        guard let m = nearMiss, now.timeIntervalSince(m.at) < 30, m.rest == Self.key(prompt),
              !learned.drawWords.contains(m.word) else { return nil }
        learned.drawWords.append(m.word)
        save()
        return m.word
    }

    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        var row = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var previous = row[0]
            row[0] = i
            for j in 1...max(b.count, 1) where !b.isEmpty {
                let cost = a[i - 1] == b[j - 1] ? previous : previous + 1
                previous = row[j]
                row[j] = min(cost, row[j] + 1, row[j - 1] + 1)
            }
        }
        return row[b.count]
    }

    // MARK: `saytv learn`

    var report: String {
        var out: [String] = []
        func list(_ title: String, _ items: [String: String]) {
            guard !items.isEmpty else { return }
            out.append("\(title) (\(items.count))")
            out += items.sorted { $0.key < $1.key }.map { "  \($0.key) → \($0.value)" }
        }
        list("Your fixes", learned.fixes)
        list("Learned words", learned.words)
        list("Learned sentences", learned.sentences)
        if !learned.drawWords.isEmpty { out.append("Also means “piirrä”: " + learned.drawWords.joined(separator: ", ")) }
        if !toRetry.isEmpty { out.append("Will ask again:"); out += toRetry.map { "  " + $0 } }
        let stuck = learned.waiting.filter { $0.value >= Self.maxAsks }.keys.sorted()
        if !stuck.isEmpty { out.append("Needs you (saytv fix \"these words\" = \"English words\"):"); out += stuck.map { "  " + $0 } }
        let misses = missLines().suffix(15).compactMap { line -> String? in
            guard let d = line.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: String] else { return nil }
            return "  \(o["at"] ?? "")  \(o["kind"] ?? ""): \(o["text"] ?? "")" + ((o["detail"] ?? "").isEmpty ? "" : "  (\(o["detail"]!))")
        }
        if !misses.isEmpty { out.append("What went wrong lately:"); out += misses }
        return out.isEmpty ? "Nothing learned and nothing gone wrong yet." : out.joined(separator: "\n")
    }
}

#if os(macOS)
/// 2. ask: one question to Apple's PCC on the Mini. One try, bounded; the caller logs a failure.
enum SayTVTeacher {
    struct Failed: Error { let why: String }

    static func ask(_ sentence: String) async throws -> SayTVMemory.Answer {
        try await withCheckedThrowingContinuation { done in
            DispatchQueue.global(qos: .userInitiated).async { done.resume(with: Result { try askNow(sentence) }) }
        }
    }

    private static func askNow(_ sentence: String) throws -> SayTVMemory.Answer {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        p.arguments = ["-o", "BatchMode=yes", "-o", "ConnectTimeout=5", "-o", "ServerAliveInterval=5",
                       ProcessInfo.processInfo.environment["SAYTV_TEACHER"] ?? "cloudcity",
                       "/usr/bin/python3 /Users/esaruoho/work/apple/bin/saytv-understand"]
        let input = Pipe(), output = Pipe(), errors = Pipe()
        p.standardInput = input; p.standardOutput = output; p.standardError = errors
        try p.run()
        let stop = DispatchWorkItem { p.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 50, execute: stop)
        try? input.fileHandleForWriting.write(contentsOf: Data(sentence.utf8))
        try? input.fileHandleForWriting.close()
        let out = output.fileHandleForReading.readDataToEndOfFile()
        let err = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        p.waitUntilExit()
        stop.cancel()
        guard p.terminationStatus == 0 else {
            throw Failed(why: "exit \(p.terminationStatus): " + err.trimmingCharacters(in: .whitespacesAndNewlines).suffix(200))
        }
        guard let answer = try? JSONDecoder().decode(SayTVMemory.Answer.self, from: out), !answer.english.isEmpty else {
            throw Failed(why: "unreadable answer: " + (String(data: out, encoding: .utf8) ?? "").prefix(200))
        }
        return answer
    }
}
#endif
