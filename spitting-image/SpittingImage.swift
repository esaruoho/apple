// SpittingImage.swift — talk to the archive's people and get answers back.
// "I would like to ask Aristotle a question, and get an answer back." — Steve Jobs
//
// A thin native face over `convey spit` (convey/convey/spitting.py):
//   people  → the sidebar (ledger seats + transcript people + extras, ~80)
//   ask     → grounded in-voice answer + the passages it stood on (always labelled SYNTH)
//   say     → instant Apple-voice audio; the face lip-flaps by audio level
//   voice   → the person's cloned voice from the Mini's voicebox, when one exists
//   face    → Gemini portrait pair (closed / open mouth), Real · Caricature · Pixel
//
// REPORT-CARD >> spitting-image/spitting-image.feature
import SwiftUI
import AppKit
import AVFoundation
import AVKit

// MARK: - convey bridge

enum Convey {
    static let bin = NSString(string: "~/work/apple/bin/convey").expandingTildeInPath

    static func env() -> [String: String] {
        var e = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        e["PATH"] = ["\(home)/.local/bin", "\(home)/work/apple/bin", "/opt/homebrew/bin",
                     "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin",
                     e["PATH"] ?? ""].joined(separator: ":")
        e["PYTHONUNBUFFERED"] = "1"
        return e
    }

    /// Run `convey spit <args> --json` off the main thread; returns the last JSON line.
    static func spit(_ args: [String], completion: @escaping (Any?, String?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: bin)
            p.arguments = ["spit"] + args + ["--json"]
            p.environment = env()
            p.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory() + "/work/convey")
            let out = Pipe(), err = Pipe()
            p.standardOutput = out; p.standardError = err
            p.standardInput = FileHandle.nullDevice
            do { try p.run() } catch {
                DispatchQueue.main.async { completion(nil, "could not start convey: \(error.localizedDescription)") }
                return
            }
            let data = out.fileHandleForReading.readDataToEndOfFile()
            let edata = err.fileHandleForReading.readDataToEndOfFile()
            p.waitUntilExit()
            let text = String(data: data, encoding: .utf8) ?? ""
            let line = text.split(separator: "\n").last(where: { $0.hasPrefix("{") || $0.hasPrefix("[") })
            var obj: Any? = nil
            if let line, let d = line.data(using: .utf8) { obj = try? JSONSerialization.jsonObject(with: d) }
            let e = obj == nil ? (String(data: edata, encoding: .utf8) ?? "").split(separator: "\n").suffix(3).joined(separator: "\n") : nil
            DispatchQueue.main.async { completion(obj, e?.isEmpty == false ? e : (obj == nil ? "no reply from convey" : nil)) }
        }
    }
}

// MARK: - model

struct Person: Identifiable, Hashable {
    let id: String          // slug
    let name: String
    let sources: [String]
    let voicebox: String?
    let clips: Int
    var faces: [String: (closed: String, open: String)]

    static func == (a: Person, b: Person) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }

    init?(_ d: [String: Any]) {
        guard let slug = d["slug"] as? String, let name = d["name"] as? String else { return nil }
        id = slug; self.name = name
        sources = d["sources"] as? [String] ?? []
        voicebox = d["voicebox"] as? String
        clips = d["clips"] as? Int ?? 0
        var f: [String: (String, String)] = [:]
        for (k, v) in (d["faces"] as? [String: Any] ?? [:]) {
            if let v = v as? [String: String], let c = v["closed"], let o = v["open"] { f[k] = (c, o) }
        }
        faces = f
    }
    var groundedBy: String {
        var parts: [String] = []
        if sources.contains("ledger") { parts.append("verified quote ledger") }
        if sources.contains("transcripts") { parts.append("interview transcripts") }
        if sources.contains("archive") { parts.append("archive papers") }
        if clips > 0 { parts.append("\(clips) filmed clips") }
        return parts.isEmpty ? "the archive" : parts.joined(separator: " + ")
    }
}

struct Citation: Identifiable { let id = UUID(); let kind: String; let text: String; let file: String }

struct RealClip: Identifiable {
    let id = UUID(); let path: String; let start: Double; let end: Double?; let text: String; let sim: Double
}

enum AnswerMode: String, CaseIterable, Identifiable {
    case both, real, synth
    var id: String { rawValue }
    var label: String { ["both": "Both", "real": "Own words", "synth": "Synth"][rawValue]! }
}

struct Turn: Identifiable {
    let id = UUID()
    let role: String        // "user" | "assistant" | "error"
    let text: String
    var citations: [Citation] = []
    var brain: String = ""
    var cloneState: String = ""   // "", "pending", "ready", "none"
    var cloneProgress: String = ""
    var quotes: String = ""
    var clonePath: String? = nil
    var audioPath: String? = nil
    var real: [RealClip] = []
}

enum FaceStyle: String, CaseIterable, Identifiable {
    case real, caricature, pixel
    var id: String { rawValue }
    var label: String { ["real": "Real", "caricature": "Caricature", "pixel": "Pixel"][rawValue]! }
}

// MARK: - speech + mouth meter

final class Speaker: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var level: Double = 0      // 0…1 mouth openness
    @Published var speaking = false
    private var player: AVAudioPlayer?
    private var timer: Timer?
    var onFinish: (() -> Void)?

    func play(_ path: String) {
        stop()
        guard let p = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: path)) else { return }
        p.isMeteringEnabled = true
        p.delegate = self
        player = p
        p.play()
        speaking = true
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            guard let self, let p = self.player else { return }
            p.updateMeters()
            let db = Double(p.averagePower(forChannel: 0))       // -160…0
            let lin = max(0, min(1, (db + 42) / 30))
            // snappy open, softer close — reads as a mouth, not a VU meter
            self.level = lin > self.level ? lin : self.level * 0.6 + lin * 0.4
        }
    }
    func stop() {
        timer?.invalidate(); timer = nil
        player?.stop(); player = nil
        speaking = false; level = 0
    }
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { self.stop(); let f = self.onFinish; self.onFinish = nil; f?() }
    }
}

// MARK: - app state

final class Studio: ObservableObject {
    @Published var people: [Person] = []
    @Published var selected: Person.ID?
    @Published var style: FaceStyle = .caricature
    @Published var conversations: [String: [Turn]] = [:]
    @Published var thinking = false
    @Published var status = "Loading the archive's people…"
    @Published var generating: Set<String> = []
    @Published var autoClone = true
    @Published var mode: AnswerMode = .both
    @Published var video: AVPlayer?
    @Published var videoCaption = ""
    private var inflight = 0
    private var pendingSpeak: (Turn, String)?
    private var endObserver: NSObjectProtocol?
    private var boundary: Any?
    private var videoQueue: [RealClip] = []
    let speaker = Speaker()

    // ── REAL: play their own filmed clips back to back, then whatever is waiting to be spoken ──
    func playClips(_ clips: [RealClip]) {
        speaker.stop()
        videoQueue = clips
        nextClip()
    }

    private func nextClip() {
        clearVideoObservers()
        guard !videoQueue.isEmpty else { finishVideo(); return }
        let c = videoQueue.removeFirst()
        // a local file, or a stream (the full film from the Mini's film-serve, or the YouTube original)
        let url = c.path.hasPrefix("http") ? URL(string: c.path)! : URL(fileURLWithPath: c.path)
        let item = AVPlayerItem(url: url)
        let pl = video ?? AVPlayer()
        pl.replaceCurrentItem(with: item)
        video = pl
        videoCaption = c.text
        pl.seek(to: CMTime(seconds: c.start, preferredTimescale: 600)) { _ in pl.play() }
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in self?.nextClip() }
        if let e = c.end, e > c.start {
            boundary = pl.addBoundaryTimeObserver(forTimes: [NSValue(time: CMTime(seconds: e, preferredTimescale: 600))], queue: .main) { [weak self] in self?.nextClip() }
        }
    }

    private func clearVideoObservers() {
        if let o = endObserver { NotificationCenter.default.removeObserver(o); endObserver = nil }
        if let b = boundary { video?.removeTimeObserver(b); boundary = nil }
    }

    private func finishVideo() {
        clearVideoObservers()
        video?.pause(); video = nil; videoCaption = ""
        if let (t, slug) = pendingSpeak { pendingSpeak = nil; if selected == slug { speak(t, slug: slug) } }
    }

    func stopAll() {
        videoQueue = []; pendingSpeak = nil
        clearVideoObservers(); video?.pause(); video = nil; videoCaption = ""
        speaker.stop()
    }

    var person: Person? { people.first { $0.id == selected } }
    var turns: [Turn] { conversations[selected ?? ""] ?? [] }

    private var refresher: Timer?

    func load() {
        Convey.spit(["people"]) { obj, err in
            guard let arr = obj as? [[String: Any]] else { self.status = err ?? "could not list people"; return }
            let fresh = arr.compactMap(Person.init)
            if fresh.map(\.id) != self.people.map(\.id) { self.people = fresh }
            else { for (i, p) in fresh.enumerated() where self.people[i].faces.count != p.faces.count { self.people[i].faces = p.faces } }
            self.status = "\(self.people.count) people in the archive"
            if self.selected == nil {
                let want = UserDefaults.standard.string(forKey: "person") ?? "tom-bearden"
                self.selected = self.people.first { $0.id == want }?.id ?? self.people.first?.id
                // self-test hook: open SpittingImage.app --args -ask "question" [-person slug]
                if let q = UserDefaults.standard.string(forKey: "ask") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.ask(q) }
                }
            }
        }
        if refresher == nil {   // faces drawn in the background appear without a relaunch
            refresher = Timer.scheduledTimer(withTimeInterval: 45, repeats: true) { [weak self] _ in self?.load() }
        }
    }

    func faceFor(_ p: Person) -> (closed: String, open: String)? {
        p.faces[style.rawValue] ?? p.faces["caricature"] ?? p.faces["real"] ?? p.faces["pixel"]
    }

    func generateFace(_ p: Person, _ s: FaceStyle, ref: String? = nil) {
        let key = "\(p.id)/\(s.rawValue)"
        guard !generating.contains(key) else { return }
        generating.insert(key)
        var args = ["face", p.id, "--style", s.rawValue]
        if let ref { args += ["--ref", ref, "--force"] }
        Convey.spit(args) { obj, err in
            self.generating.remove(key)
            if let d = obj as? [String: Any], let c = d["closed"] as? String, let o = d["open"] as? String,
               let i = self.people.firstIndex(where: { $0.id == p.id }) {
                self.people[i].faces[s.rawValue] = (c, o)
            } else { self.status = "face failed: \(err ?? "unknown")" }
        }
    }

    func ask(_ q: String) {
        guard let p = person, !q.trimmingCharacters(in: .whitespaces).isEmpty, !thinking else { return }
        let slug = p.id
        let prior = conversations[slug] ?? []
        conversations[slug, default: []].append(Turn(role: "user", text: q))
        stopAll()
        let wantReal = mode != .synth && p.clips > 0
        let wantSynth = mode != .real || p.clips == 0
        inflight = (wantReal ? 1 : 0) + (wantSynth ? 1 : 0)
        thinking = true
        if wantReal {
            Convey.spit(["real", slug, q]) { obj, _ in
                self.done()
                let d = obj as? [String: Any] ?? [:]
                let arr = (d["clips"] as? [[String: Any]] ?? []).compactMap { c -> RealClip? in
                    guard let path = c["path"] as? String else { return nil }
                    return RealClip(path: path, start: c["start"] as? Double ?? 0, end: c["end"] as? Double,
                                    text: c["text"] as? String ?? "", sim: c["sim"] as? Double ?? 0)
                }
                if arr.isEmpty {
                    if !wantSynth { self.conversations[slug, default: []].append(Turn(role: "error", text: d["error"] as? String ?? "no filmed clip matched")) }
                    return
                }
                var t = Turn(role: "real", text: "In \(p.name)'s own words, from filmed interviews")
                t.real = arr
                self.conversations[slug, default: []].append(t)
                if self.selected == slug { self.playClips(Array(arr.prefix(2))) }
            }
        }
        guard wantSynth else { return }
        // history file for the brain (last few turns)
        let hist = prior.suffix(6).filter { $0.role != "error" }.map { ["role": $0.role, "text": $0.text] }
        let hpath = NSTemporaryDirectory() + "spit-history-\(slug).json"
        if let d = try? JSONSerialization.data(withJSONObject: hist) { try? d.write(to: URL(fileURLWithPath: hpath)) }
        Convey.spit(["ask", slug, q, "--history", hpath]) { obj, err in
            self.done()
            guard let d = obj as? [String: Any], (d["ok"] as? Bool) == true, let ans = d["answer"] as? String else {
                let e = (obj as? [String: Any])?["error"] as? String ?? err ?? "no answer"
                self.conversations[slug, default: []].append(Turn(role: "error", text: e))
                return
            }
            let cits = (d["citations"] as? [[String: Any]] ?? []).map {
                Citation(kind: $0["kind"] as? String ?? "", text: $0["text"] as? String ?? "", file: $0["file"] as? String ?? "")
            }
            var t = Turn(role: "assistant", text: ans, citations: cits, brain: d["brain"] as? String ?? "")
            if let q = d["quotes"] as? [String: Int] {
                let v = q["verified"] ?? 0, u = q["unquoted"] ?? 0
                t.quotes = v + u == 0 ? "" : "\(v) quote\(v == 1 ? "" : "s") verified" + (u > 0 ? " · \(u) unquoted" : "")
            }
            t.cloneState = p.voicebox == nil ? "none" : ""
            self.conversations[slug, default: []].append(t)
            if self.video != nil { self.pendingSpeak = (t, slug) } else { self.speak(t, slug: slug) }
            if p.voicebox != nil && self.autoClone { self.requestClone(t.id, slug: slug) }
        }
    }

    private func done() { inflight -= 1; if inflight <= 0 { inflight = 0; thinking = false } }

    func speak(_ t: Turn, slug: String) {
        if let c = t.clonePath { speaker.play(c); return }
        if let a = t.audioPath { speaker.play(a); return }
        let out = NSTemporaryDirectory() + "spit-\(t.id.uuidString).wav"
        Convey.spit(["say", slug, t.text, "--out", out]) { obj, _ in
            guard FileManager.default.fileExists(atPath: out) else { return }
            self.update(slug, t.id) { $0.audioPath = out }
            if self.selected == slug { self.speaker.play(out) }
        }
    }

    func requestClone(_ id: UUID, slug: String) {
        guard let t = conversations[slug]?.first(where: { $0.id == id }) else { return }
        update(slug, id) { $0.cloneState = "pending" }
        poll(id, slug: slug, text: t.text, tries: 0)
    }

    private func poll(_ id: UUID, slug: String, text: String, tries: Int) {
        Convey.spit(["voice", slug, text]) { obj, _ in
            let d = obj as? [String: Any] ?? [:]
            if let path = d["path"] as? String {
                self.update(slug, id) { $0.cloneState = "ready"; $0.clonePath = path }
                if self.selected == slug && !self.speaker.speaking && self.video == nil { self.speaker.play(path) }
            } else if tries < 240 {
                if let n = d["parts"] as? Int, let done = d["done"] as? Int {
                    self.update(slug, id) { $0.cloneProgress = "\(done)/\(n)" }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { self.poll(id, slug: slug, text: text, tries: tries + 1) }
            } else {
                self.update(slug, id) { $0.cloneState = "timeout" }
            }
        }
    }

    private func update(_ slug: String, _ id: UUID, _ f: (inout Turn) -> Void) {
        guard var arr = conversations[slug], let i = arr.firstIndex(where: { $0.id == id }) else { return }
        f(&arr[i]); conversations[slug] = arr
    }
}

// MARK: - Duet (the Back to the Future II Cafe 80s screens: two heads talking to each other)

struct DuetLine: Identifiable {
    let id = UUID(); let slug: String; let name: String; let text: String
    var clip: RealClip? = nil; var key: String? = nil       // REAL: their own filmed clip (key = source@start)
}

final class Duet: ObservableObject {
    @Published var a: String = "tom-bearden"
    @Published var b: String = "eugene-mallove"
    @Published var topic = "Is the excess heat coming from an open system?"
    @Published var lines: [DuetLine] = []
    @Published var running = false
    @Published var talking: String? = nil        // slug whose mouth moves
    @Published var thinking: String? = nil
    @Published var maxTurns = 10
    @Published var note = ""
    @Published var real = true                   // each answers with their own filmed clip when one fits
    @Published var videoA: AVPlayer? = nil
    @Published var videoB: AVPlayer? = nil
    let speakerA = Speaker(), speakerB = Speaker()
    private var gen = 0
    private var prefetched: DuetLine? = nil
    private var endObs: NSObjectProtocol?, boundary: (AVPlayer, Any)?

    func video(_ slug: String) -> AVPlayer? { slug == a ? videoA : videoB }
    func caption(_ slug: String) -> String { talking == slug ? (lines.last { $0.slug == slug }?.text ?? "") : "" }

    func speaker(_ slug: String) -> Speaker { slug == a ? speakerA : speakerB }
    func other(_ slug: String) -> String { slug == a ? b : a }

    func start(_ names: [String: String]) {
        stop(); lines = []; running = true; gen += 1
        fetch(a, names, gen) { [weak self] l in self?.say(l, names, self!.gen) }
    }
    func stop() {
        gen += 1; running = false; talking = nil; thinking = nil; prefetched = nil
        speakerA.onFinish = nil; speakerB.onFinish = nil; speakerA.stop(); speakerB.stop()
        clearVideo()
    }

    private func clearVideo() {
        if let o = endObs { NotificationCenter.default.removeObserver(o); endObs = nil }
        if let (p, b) = boundary { p.removeTimeObserver(b); boundary = nil }
        videoA?.pause(); videoB?.pause(); videoA = nil; videoB = nil
    }

    private func fetch(_ slug: String, _ names: [String: String], _ g: Int, _ done: @escaping (DuetLine) -> Void) {
        let hist = lines.map { ["name": $0.name, "text": $0.text, "clip": $0.key ?? ""] }
        let hp = NSTemporaryDirectory() + "spit-duet-\(UUID().uuidString).json"
        if let d = try? JSONSerialization.data(withJSONObject: hist) { try? d.write(to: URL(fileURLWithPath: hp)) }
        if talking == nil { thinking = slug }
        Convey.spit(["duet", slug, "--with", other(slug), "--topic", topic, "--history", hp] + (real ? ["--real"] : [])) { obj, err in
            guard g == self.gen else { return }
            if self.thinking == slug { self.thinking = nil }
            guard let d = obj as? [String: Any], let t = d["answer"] as? String else {
                self.note = (obj as? [String: Any])?["error"] as? String ?? err ?? "no reply"; self.running = false; return
            }
            var l = DuetLine(slug: slug, name: names[slug] ?? slug, text: t)
            if let c = d["clip"] as? [String: Any], let path = c["path"] as? String {
                l.clip = RealClip(path: path, start: c["start"] as? Double ?? 0, end: c["end"] as? Double,
                                  text: t, sim: c["sim"] as? Double ?? 0)
                l.key = c["key"] as? String
            }
            done(l)
        }
    }

    private func say(_ line: DuetLine, _ names: [String: String], _ g: Int) {
        guard g == gen else { return }
        let slug = line.slug
        lines.append(line)
        let next = other(slug)
        let more = lines.count < maxTurns
        // the other one thinks while this one speaks, so the reply is ready when this one stops
        prefetched = nil
        if more { fetch(next, names, g) { l in
            if self.talking == nil && g == self.gen { self.say(l, names, g) } else { self.prefetched = l }
        } }
        let finished = {
            guard g == self.gen else { return }
            self.clearVideo()
            self.talking = nil
            if let p = self.prefetched { self.prefetched = nil; self.say(p, names, g) }
            else if !more { self.running = false }
            else { self.thinking = next }
        }
        if let c = line.clip {                       // REAL: play their own filmed words on their screen
            let url = c.path.hasPrefix("http") ? URL(string: c.path)! : URL(fileURLWithPath: c.path)
            let item = AVPlayerItem(url: url), pl = AVPlayer(playerItem: item)
            if slug == a { videoA = pl } else { videoB = pl }
            talking = slug
            pl.seek(to: CMTime(seconds: c.start, preferredTimescale: 600)) { _ in pl.play() }
            endObs = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in finished() }
            if let e = c.end, e > c.start {
                boundary = (pl, pl.addBoundaryTimeObserver(forTimes: [NSValue(time: CMTime(seconds: e, preferredTimescale: 600))], queue: .main) { finished() })
            }
            return
        }
        let out = NSTemporaryDirectory() + "spit-duet-\(UUID().uuidString).wav"
        Convey.spit(["say", slug, line.text, "--out", out]) { _, _ in
            guard g == self.gen, FileManager.default.fileExists(atPath: out) else { return }
            self.talking = slug
            let sp = self.speaker(slug)
            sp.onFinish = finished
            sp.play(out)
        }
    }
}

struct DuetView: View {
    @ObservedObject var studio: Studio
    @ObservedObject var duet: Duet
    var names: [String: String] { Dictionary(uniqueKeysWithValues: studio.people.map { ($0.id, $0.name) }) }

    func seat(_ slug: String, binding: Binding<String>) -> some View {
        let p = studio.people.first { $0.id == slug }
        return VStack(spacing: 8) {
            FaceView(speaker: duet.speaker(slug), pair: p.flatMap { $0.faces[studio.style.rawValue] ?? studio.faceFor($0) },
                     name: p?.name ?? slug, thinking: duet.thinking == slug,
                     video: duet.video(slug), caption: duet.caption(slug))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(duet.talking == slug ? Color.orange : Color.clear, lineWidth: 3))
                .frame(maxWidth: 380)
            Picker("", selection: binding) {
                ForEach(studio.people) { Text($0.name).tag($0.id) }
            }.labelsHidden().frame(maxWidth: 260).disabled(duet.running)
            Text(duet.thinking == slug ? "thinking…" : (duet.talking == slug ? "talking" : " "))
                .font(.caption).foregroundColor(.secondary)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 24) {
                seat(duet.a, binding: $duet.a)
                Image(systemName: "arrow.left.arrow.right").font(.title).foregroundColor(.secondary).padding(.top, 140)
                seat(duet.b, binding: $duet.b)
            }.padding(.top, 16)
            HStack {
                TextField("What should they talk about?", text: $duet.topic).textFieldStyle(.roundedBorder)
                Toggle("Own filmed words", isOn: $duet.real).toggleStyle(.checkbox).fixedSize().disabled(duet.running)
                    .help("Each answers with their own filmed clip when one fits; otherwise a written answer in a stand-in voice")
                Stepper("\(duet.maxTurns) turns", value: $duet.maxTurns, in: 2...40, step: 2).fixedSize()
                if duet.running {
                    Button { duet.stop() } label: { Label("Stop", systemImage: "stop.fill") }
                } else {
                    Button { duet.start(names) } label: { Label("Start talking", systemImage: "play.fill") }
                        .keyboardShortcut(.return, modifiers: .command).disabled(duet.a == duet.b || duet.topic.isEmpty)
                }
            }.padding(.horizontal, 20)
            if !duet.note.isEmpty { Text(duet.note).font(.caption).foregroundColor(.red) }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(duet.lines) { l in
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(l.name).font(.caption.bold()).foregroundColor(l.slug == duet.a ? .orange : .cyan)
                                    Text(l.clip != nil ? "REAL · filmed" : "SYNTH").font(.system(size: 9, weight: .heavy))
                                        .padding(.horizontal, 4).padding(.vertical, 1)
                                        .background((l.clip != nil ? Color.green : Color.gray).opacity(0.6)).cornerRadius(3)
                                }
                                Text(l.text).textSelection(.enabled)
                            }.id(l.id)
                        }
                    }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                }
                .onChange(of: duet.lines.count) { _ in if let l = duet.lines.last { withAnimation { proxy.scrollTo(l.id, anchor: .bottom) } } }
            }
            Text(duet.real ? "REAL lines are their own filmed words, chosen to answer each other. SYNTH lines (no clip fits) are written from their words, spoken by a stand-in voice."
                           : "SYNTH — written from each person's archived words, spoken by a stand-in voice. Not a recording.")
                .font(.caption2).foregroundColor(.secondary).padding(.bottom, 8)
        }
    }
}

// MARK: - views

struct FaceView: View {
    @ObservedObject var speaker: Speaker
    let pair: (closed: String, open: String)?
    let name: String
    let thinking: Bool
    var video: AVPlayer? = nil
    var caption: String = ""
    @State private var pulse = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18).fill(Color(white: 0.09))
            if let video {
                VideoPlayer(player: video)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .overlay(alignment: .topLeading) {
                        Text("REAL · filmed").font(.system(size: 10, weight: .heavy)).padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Color.green.opacity(0.75)).cornerRadius(4).padding(10)
                    }
                    .overlay(alignment: .bottom) {
                        if !caption.isEmpty {
                            Text(caption).font(.caption).lineLimit(3).padding(8)
                                .background(Color.black.opacity(0.65)).cornerRadius(8).padding(10)
                        }
                    }
            } else if let pair, let c = NSImage(contentsOfFile: pair.closed), let o = NSImage(contentsOfFile: pair.open) {
                ZStack {
                    Image(nsImage: c).resizable().scaledToFit()
                    Image(nsImage: o).resizable().scaledToFit().opacity(speaker.level)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .scaleEffect(1 + speaker.level * 0.012, anchor: .bottom)     // a puppet's little bob
                .opacity(thinking ? (pulse ? 0.72 : 1) : 1)
            } else {
                VStack(spacing: 10) {
                    Text(initials).font(.system(size: 96, weight: .black, design: .rounded))
                        .foregroundColor(Color(white: 0.35 + speaker.level * 0.5))
                    Text("no face yet").font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { pulse = true } }
    }
    var initials: String { name.split(separator: " ").compactMap { $0.first }.prefix(2).map(String.init).joined() }
}

struct TurnView: View {
    let turn: Turn
    let name: String
    let replay: () -> Void
    let clone: () -> Void
    var playReal: ([RealClip]) -> Void = { _ in }
    @State private var showSources = false

    var body: some View {
        VStack(alignment: turn.role == "user" ? .trailing : .leading, spacing: 4) {
            if turn.role == "user" {
                Text(turn.text).padding(10).background(Color.accentColor.opacity(0.28)).cornerRadius(12)
                    .textSelection(.enabled)
            } else if turn.role == "real" {
                HStack(spacing: 6) {
                    Text("REAL").font(.system(size: 9, weight: .heavy)).padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Color.green.opacity(0.3)).cornerRadius(4)
                        .help("Cut from this person's own filmed interviews: their real voice and face.")
                    Text(turn.text).font(.caption.bold()).foregroundColor(.secondary)
                    Button { playReal(turn.real) } label: { Label("Play all", systemImage: "play.rectangle.fill") }.buttonStyle(.link).font(.caption)
                }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(turn.real) { c in
                        HStack(alignment: .top, spacing: 8) {
                            Button { playReal([c]) } label: { Image(systemName: "play.circle.fill").font(.title3) }.buttonStyle(.borderless)
                            Text("\u{201C}\(c.text)\u{201D}").font(.callout).italic().textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Text(String(format: "%.2f", c.sim)).font(.caption2).foregroundColor(.secondary)
                                .help("How closely this clip matches your question (cosine similarity)")
                        }
                    }
                }.padding(10).background(Color.green.opacity(0.08)).cornerRadius(12)
            } else if turn.role == "error" {
                Text("⚠︎ \(turn.text)").font(.callout).foregroundColor(.orange).textSelection(.enabled)
            } else {
                Text(name).font(.caption.bold()).foregroundColor(.secondary)
                Text(turn.text).padding(10).background(Color(white: 0.16)).cornerRadius(12)
                    .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Text("SYNTH").font(.system(size: 9, weight: .heavy)).padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Color.orange.opacity(0.25)).cornerRadius(4)
                        .help("Written from this person's own words in the archive, then spoken by a voice. Not recorded speech.")
                    Button { replay() } label: { Label("Replay", systemImage: "play.fill") }.buttonStyle(.link)
                    switch turn.cloneState {
                    case "pending": HStack(spacing: 4) { ProgressView().controlSize(.mini); Text("cloned voice on its way… \(turn.cloneProgress)") }.font(.caption)
                    case "ready": Label("cloned voice", systemImage: "waveform").font(.caption).foregroundColor(.green)
                    case "none", "": EmptyView()
                    default: Button("retry cloned voice") { clone() }.buttonStyle(.link)
                    }
                    if !turn.citations.isEmpty {
                        Button { showSources.toggle() } label: {
                            Label("Sources (\(turn.citations.count))", systemImage: showSources ? "chevron.down" : "chevron.right")
                        }.buttonStyle(.link)
                    }
                    if !turn.quotes.isEmpty {
                        Text(turn.quotes).font(.caption2).foregroundColor(.green)
                            .help("Phrases in quotation marks were checked word-for-word against the cited passages; any that were not found lost their quotation marks.")
                    }
                    if !turn.brain.isEmpty { Text("brain: \(turn.brain)").font(.caption2).foregroundColor(.secondary) }
                }.font(.caption)
                if showSources {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(turn.citations.enumerated()), id: \.element.id) { i, c in
                            Text("[\(i + 1)] \(c.kind == "ledger" ? "✅ ledger" : "source") — \(c.text)")
                                .font(.caption).foregroundColor(.secondary).textSelection(.enabled)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }.padding(8).background(Color(white: 0.11)).cornerRadius(8)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: turn.role == "user" ? .trailing : .leading)
    }
}

struct ContentView: View {
    @StateObject var studio = Studio()
    @StateObject var duet = Duet()
    @State private var duetMode = false
    @State private var query = ""
    @State private var search = ""
    @State private var showHelp = false
    @State private var listening = false
    private let dictation = OnDeviceDictation()

    var filtered: [Person] {
        search.isEmpty ? studio.people : studio.people.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationSplitView {
            List(filtered, selection: $studio.selected) { p in
                HStack(spacing: 8) {
                    if let f = studio.faceFor(p), let img = NSImage(contentsOfFile: f.closed) {
                        Image(nsImage: img).resizable().scaledToFill().frame(width: 28, height: 28).clipShape(Circle())
                    } else {
                        Circle().fill(Color(white: 0.2)).frame(width: 28, height: 28)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(p.name).lineLimit(1)
                        Text(p.groundedBy).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                    }
                }.tag(p.id)
            }
            .searchable(text: $search, placement: .sidebar, prompt: "Find a person")
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
            .safeAreaInset(edge: .bottom) {
                Text(studio.status).font(.caption2).foregroundColor(.secondary).padding(6)
            }
        } detail: {
            if duetMode { DuetView(studio: studio, duet: duet) }
            else if let p = studio.person { detail(p) } else { Text("Pick someone to talk to").foregroundColor(.secondary) }
        }
        .toolbar {
            ToolbarItem {
                Toggle(isOn: $duetMode) { Label("Duet", systemImage: "person.2.wave.2") }
                    .toggleStyle(.button).help("Two people talk to each other (Back to the Future II, Café 80s)")
                    .onChange(of: duetMode) { on in if !on { duet.stop() } else { studio.stopAll() } }
            }
            ToolbarItem {
                Picker("Answer", selection: $studio.mode) {
                    ForEach(AnswerMode.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented)
                 .help("Own words = their real filmed clips · Synth = written from their words, spoken by a voice · Both = clips first, then the written answer")
            }
            ToolbarItem {
                Picker("Face", selection: $studio.style) {
                    ForEach(FaceStyle.allCases) { Text($0.label).tag($0) }
                }.pickerStyle(.segmented).help("Face style")
            }
            ToolbarItem {
                Button { showHelp.toggle() } label: { Image(systemName: "questionmark.circle") }
                    .popover(isPresented: $showHelp) {
                        AppHelpView(appName: "Spitting Image",
                                    tagline: "Ask the archive's people a question and get an answer back, in their voice, from their own words. \"I would like to ask Aristotle a question, and get an answer back.\"",
                                    usage: [("person.2", "Pick a person in the sidebar (search by name)."),
                                            ("mic", "Type a question, or press the mic and speak it. Press Return to ask."),
                                            ("theatermasks", "Real / Caricature / Pixel switches the face. 'Draw this face' makes one with Gemini."),
                                            ("waveform", "People with a cloned voice (e.g. Tom Bearden) answer again in that voice when the Mac Mini returns it."),
                                            ("text.quote", "Sources lists the ledger and transcript passages the answer was written from."),
                                            ("person.2.wave.2", "Duet: pick two people and a topic, press Start, and they talk to each other, each answering the other from their own archived words."),
                                            ("film", "Own words / Synth / Both: people with filmed interviews answer first with their REAL clips, then with a written SYNTH answer.")],
                                    note: "REAL answers are their own filmed words, cut from interviews (convey oracle). SYNTH answers are written by a model from their archived words and are never presented as recordings. Backend: convey spit (convey/convey/spitting.py).")
                    }
            }
        }
        .onAppear {
            studio.load()
            // self-test hook: open SpittingImage.app --args -duet "topic" [-duetA slug -duetB slug]
            if let t = UserDefaults.standard.string(forKey: "duet") {
                duetMode = true; duet.topic = t
                if let a = UserDefaults.standard.string(forKey: "duetA") { duet.a = a }
                if let b = UserDefaults.standard.string(forKey: "duetB") { duet.b = b }
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    duet.start(Dictionary(uniqueKeysWithValues: studio.people.map { ($0.id, $0.name) }))
                }
            }
            dictation.onText = { text, _ in query = text }
            dictation.onStateChange = { running in
                listening = running
                if !running && !query.isEmpty { send() }
            }
            dictation.onError = { studio.status = $0 }
        }
        .onReceive(NotificationCenter.default.publisher(for: .showAppHelp)) { _ in showHelp = true }
        .onChange(of: studio.selected) { _ in studio.stopAll() }
    }

    func send() {
        let q = query; query = ""
        studio.ask(q)
    }

    @ViewBuilder func detail(_ p: Person) -> some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 10) {
                FaceView(speaker: studio.speaker, pair: p.faces[studio.style.rawValue] ?? studio.faceFor(p),
                         name: p.name, thinking: studio.thinking, video: studio.video, caption: studio.videoCaption)
                    .frame(maxWidth: 360)
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        guard let pr = providers.first else { return false }
                        _ = pr.loadObject(ofClass: URL.self) { url, _ in
                            guard let url, ["jpg", "jpeg", "png", "heic"].contains(url.pathExtension.lowercased()) else { return }
                            var path = url.path
                            if url.pathExtension.lowercased() == "heic" {   // Gemini wants jpeg/png
                                let out = NSTemporaryDirectory() + "spit-ref-\(UUID().uuidString).jpg"
                                let t = Process(); t.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
                                t.arguments = ["-s", "format", "jpeg", url.path, "--out", out]
                                try? t.run(); t.waitUntilExit(); path = out
                            }
                            DispatchQueue.main.async { studio.generateFace(p, studio.style, ref: path) }
                        }
                        return true
                    }
                Text(p.name).font(.title2.bold())
                Text("speaks from: \(p.groundedBy)").font(.caption).foregroundColor(.secondary)
                Text("Drop a photo on the face to redraw it in their likeness").font(.caption2).foregroundColor(.secondary)
                if p.faces[studio.style.rawValue] == nil {
                    if studio.generating.contains("\(p.id)/\(studio.style.rawValue)") {
                        HStack { ProgressView().controlSize(.small); Text("drawing \(studio.style.label.lowercased()) face…") }.font(.caption)
                    } else {
                        Button("Draw this face (\(studio.style.label))") { studio.generateFace(p, studio.style) }
                    }
                }
                if p.voicebox != nil {
                    Toggle("Answer again in cloned voice", isOn: $studio.autoClone).font(.caption).toggleStyle(.checkbox)
                }
                if studio.thinking { HStack { ProgressView().controlSize(.small); Text("\(p.name.split(separator: " ").last ?? "") is thinking…") }.font(.caption) }
                Spacer()
            }
            .padding(20).frame(minWidth: 260, idealWidth: 360, maxWidth: 400)

            Divider()

            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            if studio.turns.isEmpty {
                                Text("Ask \(p.name) anything.").foregroundColor(.secondary).padding(.top, 40)
                            }
                            ForEach(studio.turns) { t in
                                TurnView(turn: t, name: p.name,
                                         replay: { studio.speak(t, slug: p.id) },
                                         clone: { studio.requestClone(t.id, slug: p.id) },
                                         playReal: { studio.playClips($0) }).id(t.id)
                            }
                        }.padding(16)
                    }
                    .onChange(of: studio.turns.count) { _ in
                        if let last = studio.turns.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
                Divider()
                HStack(spacing: 8) {
                    Button { dictation.toggle() } label: {
                        Image(systemName: listening ? "mic.fill" : "mic").foregroundColor(listening ? .red : .primary)
                    }.help("Speak your question").buttonStyle(.borderless).font(.title3)
                    TextField("Ask \(p.name)…", text: $query).textFieldStyle(.roundedBorder)
                        .onSubmit { send() }.disabled(studio.thinking)
                    Button("Ask") { send() }.keyboardShortcut(.return, modifiers: .command)
                        .disabled(studio.thinking || query.isEmpty)
                    if studio.speaker.speaking || studio.video != nil {
                        Button { studio.stopAll() } label: { Image(systemName: "stop.fill") }.help("Stop speaking")
                    }
                }.padding(12)
            }
            .frame(minWidth: 380, maxWidth: .infinity)
        }
    }
}

@main
struct SpittingImageApp: App {
    init() { NSApplication.shared.appearance = NSAppearance(named: .darkAqua) }
    var body: some Scene {
        WindowGroup("Spitting Image") {
            ContentView().preferredColorScheme(.dark).frame(minWidth: 1000, minHeight: 600)
        }
        .defaultSize(width: 1320, height: 840)
        .commands { AppHelpCommand(appName: "Spitting Image") }
    }
}
