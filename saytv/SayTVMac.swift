// SayTVMac — everything only the Mac can do, driving the shared SayTVModel:
//   · hears you, all the time, in English and Finnish (shared/ContinuousDictation.swift)
//   · draws pictures on request with Apple's on-device image generator (Image Playground)
//   · copies its picture to SayTV apps on Apple TVs (SayTVRelay)
//   · moves its window onto an AirPlay display when one appears
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import AppKit
import SwiftUI
import ImagePlayground

final class SayTVMac {
    private unowned let model: SayTVModel
    private let relay = SayTVRelay()
    private let ear: ContinuousDictation
    private var paintJob: Task<Void, Never>?
    private let memory = SayTVMemory()
    private let decks = SayTVDecks()
    private let rooms = SayTVEightBit()
    private let programmes = SayTVProgrammes()
    private var roomJob: Process?
    private var retryTimer: Timer?

    init(model: SayTVModel) {
        self.model = model
        let saved = ProcessInfo.processInfo.environment["SAYTV_LANG"] ?? UserDefaults.standard.string(forKey: "language")
        ear = ContinuousDictation(locales: [("en", "en-US"), ("fi", "fi-FI")], active: saved)
    }

    func start() {
        model.route = { [weak self] raw in self?.route(raw) }
        model.onZoom = { [weak self] in self?.zoom(words: "") }
        model.onZoomPick = { [weak self] i in self?.zoomPick(i) }
        model.onPassage = { [weak self] id in self?.openPassage(id) }
        model.onZoomStep = { [weak self] by in self?.zoomStep(by) }
        model.onPassageBoard = { [weak self] i in self?.passagePick(i) }
        model.onGemini = { [weak self] in self?.askGemini() }
        model.onZoomClose = { [weak self] in self?.model.passage = nil; self?.model.zoom = nil }
        watchKeys()
        XanaduServer.shared.warm()
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in XanaduServer.shared.stop() }
        model.onShow = { [weak self] s in self?.relay.send(s.setPath) }
        relay.onChange = { [weak self] names in
            guard let self else { return }
            let fresh = !names.isEmpty && names != self.model.tvNames
            self.model.tvNames = names
            if fresh { self.relay.send(self.model.state.setPath) }   // a TV that just appeared gets the current picture
        }
        relay.start()
        startListening()
        watchScreens()
        retryWaiting()
        retryTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in self?.retryWaiting() }
    }

    // MARK: listening

    private func startListening() {
        let meter = model.meter
        meter.language = ear.active
        ear.vocabulary = SayState.vocabulary
        ear.onLevel = { level in meter.level = level }
        ear.onProblem = { problem in
            meter.problem = problem
            meter.listening = problem == nil
        }
        model.typed = { [weak self] text in
            guard let self else { return }
            if self.zoomHears(text) != nil { return }
            if self.programmeHears(text) != nil { return }
            self.perform(text)
        }
        ear.onEvent = { [weak self] line in self?.log(line) }
        ear.patience = { SayState.wantsMore($0) ? 1.5 : 0.6 }     // "draw a …" gets time to finish
        ear.onLanguage = { code in
            meter.language = code
            UserDefaults.standard.set(code, forKey: "language")
        }
        // Shapes, colours and flags appear while you are still speaking…
        ear.onPartial = { [weak self] text, _ in
            meter.partial = text
            self?.model.hear(text)
        }
        // …a picture is drawn when the sentence is finished, so the whole request is known.
        ear.onUtterance = { [weak self] text, language in
            guard let self else { return true }
            meter.partial = ""
            if let took = self.zoomHears(text) { return took }        // "zoom", and on the zoom screen a number or "back"
            if let took = self.programmeHears(text) { return took }   // "programme demo", "add this to programme demo", its "next"
            var understood = self.model.hear(text)
            if self.model.once(text) { understood = true }         // "next", "takaisin", a stir: the story, or a deck's pages
            let room = SayEightBit.ask(text)
            if let room, self.eightBit(room) { understood = true }
            if room == nil, let q = SayDeck.query(text), self.openDeck(q) { understood = true }
            // A name on its own opens boards only when typed: said aloud, any talk in the room would open boards.
            if room == nil, let prompt = SayState.imagePrompt(text) {
                self.log("drawing “\(prompt)”")
                self.draw(prompt)
                understood = true
            }
            if let wanted = SayState.languageSwitch(text), wanted != language {
                self.ear.setLanguage(wanted)       // "Finnish" said in English, "englanti" said in Finnish
            }
            if !understood { self.memory.notUnderstood(text) }     // "piirrä" misheard? ordinary talk is not kept
            return understood                      // false → the same audio is tried in the other language
        }
        ear.start()
    }

    /// The last things that happened, newest last: `saytv log` (why did it not hear me?).
    private var events: [String] = []
    private func log(_ line: String) {
        let stamp = Date().formatted(date: .omitted, time: .standard)
        events.append("\(stamp)  \(line)")
        if events.count > 60 { events.removeFirst(events.count - 60) }
    }

    /// Do what a typed line (or a line of a programme) says: boards, a room, a scene, a shape, else a picture.
    private func perform(_ text: String) {
        if let ask = SayEightBit.ask(text) { eightBit(ask); return }
        if let q = SayDeck.query(text) { openDeck(q); return }
        if let q = SayDeck.bare(text, in: decks.names()), openDeck(q) { return }     // "zirbes" alone names its boards
        if let prompt = SayState.typedPicture(text) {
            log("typed “\(text)” → drawing “\(prompt)”")
            draw(prompt)
        } else {
            log("typed “\(text)”")
            model.hear(text)
            model.once(text)
        }
    }

    // MARK: zoom (SayTVZoom.swift)

    private var zoomRun = 0

    /// Nil when the words are not about zoom. Else whether they did something.
    private func zoomHears(_ text: String) -> Bool? {
        if SayZoom.desk(text) { return goOnFromDesk() }
        if let words = SayZoom.ask(text) {
            if SayZoom.out(text) { let was = model.zoom != nil; model.zoom = nil; return was }
            return zoom(words: words)
        }
        if let open = model.passage {               // a passage whole: walk its ledger, or go back to the list
            let w = SayState.words(text)
            if w.count == 1, let i = SayZoom.pick(text) { return passagePick(i) }      // a number: that whiteboard set
            // next / previous: the found quotes one after the other; from a passage reached some other way, its ledger.
            let found = model.zoom?.quotes ?? [], here = found.firstIndex(where: { $0.id == open.id })
            if w.contains(where: { ["previous", "edellinen"].contains($0) }) {
                if let here { if here > 0 { openPassage(found[here - 1].id) } } else if let id = open.previous { openPassage(id) }
                return true
            }
            if w.contains(where: { SayStory.nextWords.contains($0) }) {
                if let here { if here + 1 < found.count { openPassage(found[here + 1].id) } } else if let id = open.next { openPassage(id) }
                return true
            }
            if w.contains(where: { SayStory.backWords.contains($0) }) { openPassage(nil); return true }
            return nil
        }
        guard let zoom = model.zoom else { return nil }
        if SayZoom.gemini(text) { askGemini(); return true }
        if let n = SayZoom.columns(text) { model.zoomColumns = n; return true }      // "three columns"
        if let i = SayZoom.quote(text) {            // "quote three": that one, large
            guard zoom.quotes.indices.contains(i) else { return false }
            model.zoom?.at = i
            return true
        }
        let w = SayState.words(text)
        if SayZoom.whole(text), zoom.quotes.indices.contains(zoom.at) { openPassage(zoom.quotes[zoom.at].id); return true }
        if w.contains(where: { ["previous", "edellinen"].contains($0) }) { zoomStep(-1); return true }
        if w.contains(where: { SayStory.nextWords.contains($0) }) { zoomStep(1); return true }
        if let turn = SayProgramme.turn(text), turn == .back { model.zoom = nil; return true }
        if w.count == 1, let i = SayZoom.pick(text) { return zoomPick(i) }          // a number alone is always a board of the list
        if SayState.understood(text).isEmpty, SayProgramme.turn(text) == nil, let i = SayZoom.pick(text) { return zoomPick(i) }
        return nil
    }

    /// "go on from the desk": what was last open on the graph page, here; what comes next is a branch of that step.
    private func goOnFromDesk() -> Bool {
        guard let left = SayTVTrail.desk() else { log("the desk has left nothing today or yesterday"); return false }
        if let anchor = left.anchor {
            model.zoom = nil
            stepBoards = left.today ? left.id : nil; stepZoom = nil; stepPassage = nil
            openPassage(anchor, desk: true)
            return true
        }
        guard let name = left.deck, let deck = decks.named(name) else { log("the boards the desk had open are not here"); return false }
        show(deck, heard: "from the desk", from: left.today ? left.id : nil)
        return true
    }

    /// Look for more about the marked part of the board on screen (or about the words said).
    @discardableResult
    private func zoom(words: String) -> Bool {
        let s = model.state
        guard s.deck != nil, model.deckFiles.indices.contains(s.slide) else { log("zoom: there is no board on the screen"); return false }
        let file = model.deckFiles[s.slide], mark = model.selection, skip = model.deckTitles.indices.contains(s.slide) ? model.deckTitles[s.slide] : s.deck
        zoomRun += 1
        let run = zoomRun
        model.zoom = SayZoomFound(crop: SayTVZoom.crop(file, to: mark), text: words)      // the marked part is there at once
        log("zoom: " + (words.isEmpty ? (mark == nil ? "the whole board" : "the marked part") : "“\(words)”"))
        var step: [String: Any] = ["deck": skip ?? "", "file": file, "picture": s.slide + 1]
        if let mark { step["mark"] = [mark.minX, mark.minY, mark.width, mark.height].map { (Double($0) * 1000).rounded() / 1000 } }
        if !words.isEmpty { step["words"] = words }
        stepZoom = trail.add("zoom", from: stepBoards, step)
        stepPassage = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let crop = SayTVZoom.crop(file, to: mark)
            let text = words.isEmpty ? (crop.map(SayTVZoom.read) ?? "") : words
            DispatchQueue.main.async {
                guard let self, run == self.zoomRun, self.model.zoom != nil else { return }
                self.model.zoom?.crop = crop
                self.model.zoom?.text = text
                self.model.zoom?.boards = self.decks.related(SayZoom.keywords(text), limit: 5, not: skip).map { .init(name: $0.name, pictures: $0.files.count) }
                self.log("zoom read: “\(text.prefix(140))” → \(self.model.zoom?.boards.count ?? 0) boards")
                if words.isEmpty, !text.isEmpty { self.trail.add("read", from: self.stepZoom, ["text": text]) }
                if SayZoom.keywords(text).isEmpty { self.model.zoom?.busy = false; self.model.zoom?.problem = "No words could be read there."; return }
            }
            guard !SayZoom.keywords(text).isEmpty else { return }
            let result = Result { try SayTVZoom.archive(text) }
            DispatchQueue.main.async {
                guard let self, run == self.zoomRun, self.model.zoom != nil else { return }
                self.model.zoom?.busy = false
                switch result {
                case .success(let quotes):
                    self.model.zoom?.quotes = quotes; self.log("zoom: \(quotes.count) passages from the archive")
                    if let first = quotes.first { self.trail.add("quote", from: self.stepZoom, ["anchor": first.id]) }
                case .failure(let error): self.model.zoom?.problem = (error as? SayTVPainter.Unavailable)?.why ?? "The Xanadu archive could not be asked."
                }
            }
        }
        return true
    }

    /// The next or the previous found quote, large.
    private func zoomStep(_ by: Int) {
        guard let zoom = model.zoom, !zoom.quotes.isEmpty else { return }
        let to = max(0, min(zoom.quotes.count - 1, zoom.at + by))
        guard to != zoom.at else { return }
        model.zoom?.at = to
        trail.add("quote", from: stepZoom, ["anchor": zoom.quotes[to].id])
    }

    /// Let Gemini read the marked part and choose the passages. This is the one part of zoom that leaves the Mac.
    private func askGemini() {
        guard let zoom = model.zoom, !zoom.asking, !zoom.text.isEmpty else { return }
        let run = zoomRun, text = zoom.text, crop = zoom.crop
        model.zoom?.asking = true
        log("zoom: asking Gemini about the marked part")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try SayTVZoom.gemini(text, crop: crop) }
            DispatchQueue.main.async {
                guard let self, run == self.zoomRun, self.model.zoom != nil else { return }
                self.model.zoom?.asking = false
                switch result {
                case .success(let got):
                    self.model.zoom?.about = got.about
                    self.trail.add("gemini", from: self.stepZoom, ["about": got.about, "chose": got.quotes.map(\.id)])
                    if !got.quotes.isEmpty {        // Gemini's choices first, then the ones it passed over
                        let chosen = Set(got.quotes.map(\.id))
                        let rest = (self.model.zoom?.quotes ?? []).filter { !chosen.contains($0.id) }
                        self.model.zoom?.quotes = got.quotes + rest
                        self.model.zoom?.at = 0
                    }
                    self.log("zoom: Gemini chose \(got.quotes.count) passages")
                case .failure(let error):
                    self.log("zoom: " + ((error as? SayTVPainter.Unavailable)?.why ?? "\(error)"))
                    self.model.zoom?.about = (error as? SayTVPainter.Unavailable)?.why ?? "Gemini could not be asked."
                }
            }
        }
    }

    private var passageRun = 0

    /// Show one passage of the archive whole (nil closes it): what is known at once, the page around it when Xanadu answers.
    private func openPassage(_ id: String?, desk: Bool = false) {
        passageRun += 1
        guard let id else { model.passage = nil; stepPassage = nil; return }
        let run = passageRun
        // The trail: a found quote opened is a branch of the marked part; a ledger step or a similar wording, of the page before.
        let found = !desk && (model.zoom?.quotes ?? []).contains { $0.id == id }
        let before = model.passage?.id
        stepPassage = trail.add("passage", from: found ? (stepZoom ?? stepBoards) : (stepPassage ?? stepZoom ?? stepBoards), ["anchor": id])
        keepInXanadu(id, by: found || desk ? nil : before, desk: desk)
        var start = SayPassage(id: id)
        if let known = (model.zoom?.quotes ?? []).first(where: { $0.id == id }) ?? model.passage?.near.first(where: { $0.id == id }) {
            start.who = known.who; start.title = known.title; start.words = known.words
        } else { start.who = String(id.prefix { $0 != "-" }) }
        start.boards = boards(for: start)
        model.passage = start
        if let i = model.zoom?.quotes.firstIndex(where: { $0.id == id }) { model.zoom?.at = i }   // esc lands on the same quote
        log("passage \(id)")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try SayTVZoom.passage(id) }
            DispatchQueue.main.async {
                guard let self, run == self.passageRun, self.model.passage != nil else { return }
                switch result {
                case .success(var whole):
                    whole.before = Self.tidy(whole.before); whole.after = Self.tidy(whole.after)
                    whole.boards = self.boards(for: whole)
                    self.model.passage = whole
                case .failure(let error):
                    self.model.passage?.busy = false
                    self.model.passage?.problem = (error as? SayTVPainter.Unavailable)?.why ?? "The Xanadu archive could not be asked."
                }
            }
        }
    }

    /// A page opened is handed to the Xanadu archive: into the journey's trail, with a remark on how it was reached.
    private func keepInXanadu(_ id: String, by way: String?, desk: Bool = false) {
        let s = model.state, name = desk ? "SayTV · from the desk" : journey, step = stepPassage
        let deck = (model.deckTitles.indices.contains(s.slide) ? model.deckTitles[s.slide] : s.deck) ?? ""
        var note = "Reached in SayTV from the board “\(deck)”, picture \(s.slide + 1)"
        if desk { note = "Opened in SayTV from the graph page at the desk" }
        else if let text = model.zoom?.text, !text.isEmpty { note += ", marked part: “" + text.prefix(220) + (text.count > 220 ? "…" : "") + "”" }
        if let way { note += ", by way of \(way)" }
        note += "."
        trail.keep(anchor: id, trail: name, note: note) { [weak self] kept, why in
            guard let self else { return }
            self.log(kept ? "Xanadu: \(id) kept in the trail “\(name)”" : "Xanadu: \(id) not kept (\(why))")
            var line: [String: Any] = ["anchor": id, "trail": name]
            if !kept { line["problem"] = why }
            self.trail.add("xanadu", from: step, line)
        }
    }

    /// "=== Page 154 ===" and the like are marks of the text file, not of the book.
    private static func tidy(_ text: String) -> String {
        var out = text
        while let a = out.range(of: "=== Page "), let b = out.range(of: "===", range: a.upperBound..<out.endIndex), out.distance(from: a.upperBound, to: b.lowerBound) < 12 {
            out.replaceSubrange(a.lowerBound..<b.upperBound, with: "")
        }
        return out.replacingOccurrences(of: "  ", with: " ")
    }

    /// Board sets to go on to from a passage: first the person's own, then those about its words.
    private func boards(for passage: SayPassage) -> [SayZoomFound.Board] {
        let current = model.deckTitles.indices.contains(model.state.slide) ? model.deckTitles[model.state.slide] : model.state.deck
        var found = decks.related(SayState.words(passage.who).filter { $0.count >= 4 }, limit: 5, not: nil)
        found += decks.related(SayZoom.keywords(passage.title + " " + passage.words), limit: 8, not: current)
        var seen: Set<String> = [], out: [SayZoomFound.Board] = []
        for deck in found where seen.insert(deck.name).inserted { out.append(.init(name: deck.name, pictures: deck.files.count)) }
        return Array(out.prefix(8))
    }

    @discardableResult
    private func passagePick(_ i: Int) -> Bool {
        guard let boards = model.passage?.boards else { return false }
        return open(related: boards, from: i)
    }

    // MARK: keys

    private var keyMonitor: Any?

    /// → and ← turn the page (as "next" and "back" do), esc closes what is on top. Not while text is being typed.
    private func watchKeys() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return event }
            // While zoom is open the arrows and esc are always its own. Otherwise they are left alone while text is being typed.
            // Only real words count as typing: a stray space in the line must not take the arrows and esc away.
            let field = NSApp.keyWindow?.firstResponder as? NSTextView
            let typed = (field?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if typed.isEmpty, let field, !field.string.isEmpty, [123, 124, 125, 126, 53, 36, 49].contains(event.keyCode) { field.string = "" }
            let zoomed = self.model.zoom != nil || self.model.passage != nil
            if [123, 124, 125, 126, 53, 36, 49].contains(event.keyCode) { self.log("key \(event.keyCode)" + (typed.isEmpty ? "" : " while “\(typed)” is typed") + (zoomed ? " (zoom open)" : "")) }
            if !typed.isEmpty, !(zoomed && event.keyCode != 36) { return event }
            switch event.keyCode {
            case 124: self.key("next"); return nil
            case 123: self.key("previous"); return nil
            case 125 where self.model.passage != nil: if let id = self.model.passage?.next { self.openPassage(id) }; return nil      // ↓ on in the ledger
            case 126 where self.model.passage != nil: if let id = self.model.passage?.previous { self.openPassage(id) }; return nil  // ↑ back in the ledger
            case 36 where self.model.zoom != nil && self.model.passage == nil:      // ↩ the page around the quote on screen
                if !typed.isEmpty { return event }
                if let z = self.model.zoom, z.quotes.indices.contains(z.at) { self.openPassage(z.quotes[z.at].id); return nil }
                return event
            case 49 where self.model.selection != nil && self.model.zoom == nil && typed.isEmpty:   // space on a marked part: zoom into it
                self.zoom(words: "")
                return nil
            case 53:
                if self.model.passage != nil { self.openPassage(nil) }
                else if self.model.zoom != nil { self.model.zoom = nil }
                else if self.model.selection != nil { self.model.selection = nil }
                else if self.comeBack() { }
                else { return event }
                return nil
            default: return event
            }
        }
    }

    private func key(_ word: String) {
        if model.zoom != nil, model.passage == nil { zoomStep(word == "next" ? 1 : -1); return }   // the found quotes, one at a time
        if zoomHears(word) != nil { return }
        if programmeHears(word) != nil { return }
        model.once(word)
    }

    /// Open the board set with this number on the zoom screen.
    // MARK: the trail (SayTVTrail.swift)

    private let trail = SayTVTrail()
    /// The steps the screen stands on now: the board set, the marked part, the page.
    private var stepBoards: Int?, stepZoom: Int?, stepPassage: Int?
    /// The board set the journey started from: the name of its Xanadu trail.
    private var journey: String { "SayTV · " + (cameFrom.first?.state.deck ?? model.state.deck ?? "boards") }

    /// Where zoom was left for a related board, so esc comes back to it.
    private struct Place { let state: SayState; let files: [String]; let titles: [String]; let mark: CGRect?; let zoom: SayZoomFound?; let passage: SayPassage?
                           let steps: (Int?, Int?, Int?) }
    private var cameFrom: [Place] = []

    /// Open a related board set. The other related sets follow it, so "next" keeps going through all
    /// of what was found instead of stopping at a set of one picture. Esc comes back to the zoom screen.
    @discardableResult
    private func zoomPick(_ i: Int) -> Bool {
        guard let zoom = model.zoom else { return false }
        return open(related: zoom.boards, from: i)
    }

    /// From the zoom screen or from a passage: board i, then the others of the list. Esc comes back.
    private func open(related boards: [SayZoomFound.Board], from i: Int) -> Bool {
        guard boards.indices.contains(i) else { return false }
        let order = Array(boards[i...]) + Array(boards[..<i])
        var files: [String] = [], titles: [String] = []
        for board in order {
            guard let deck = decks.named(board.name) else { continue }
            files += deck.files
            titles += deck.files.map { _ in deck.name }
        }
        guard !files.isEmpty else { return false }
        cameFrom.append(Place(state: model.state, files: model.deckFiles, titles: model.deckTitles, mark: model.selection, zoom: model.zoom, passage: model.passage,
                              steps: (stepBoards, stepZoom, stepPassage)))
        stepBoards = trail.add("boards-from", from: stepPassage ?? stepZoom ?? stepBoards, ["sets": order.map(\.name)])
        stepZoom = nil; stepPassage = nil
        log("zoom: opening \(order[0].name), then the other related sets (\(files.count) pictures); esc comes back")
        paintJob?.cancel()
        var s = SayState()
        s.color = model.state.color
        s.deck = "related to " + (model.passage?.id ?? model.state.deck ?? "this")
        s.slides = files.count
        s.heard = order[0].name
        model.deckFiles = files
        model.deckTitles = titles
        model.show(s)
        return true
    }

    /// Back to the zoom screen a related board was opened from. False when there is none.
    private func comeBack() -> Bool {
        guard let place = cameFrom.popLast() else { return false }
        model.deckFiles = place.files
        model.deckTitles = place.titles
        model.show(place.state)
        model.selection = place.mark
        model.zoom = place.zoom
        model.passage = place.passage
        (stepBoards, stepZoom, stepPassage) = place.steps
        log("back to " + (place.passage.map { "the passage " + $0.id } ?? "the zoom screen"))
        return true
    }

    // MARK: programmes (SayTVProgramme.swift)

    /// Nil when the words are not about a programme. Else whether they did something.
    private func programmeHears(_ text: String) -> Bool? {
        switch SayProgramme.ask(text) {
        case .open(let said):
            guard let found = programmes.find(said) else {
                log("no programme fits “\(said)” (there are: \(programmes.names.joined(separator: ", ")))")
                return false
            }
            programmes.running = found
            log("programme “\(found.name)”: \(found.steps.count) steps")
            step(to: 0)
            return true
        case .add(let said):
            guard let line = currentLine() else { log("programme: nothing on the screen to add"); return false }
            guard let (name, count) = programmes.add(line, to: said) else { log("programme: could not write “\(said)”"); return false }
            log("programme “\(name)”: step \(count) is now “\(line)”")
            if programmes.running?.name == name { programmes.running = nil; showProgramme() }   // the file changed under it
            return true
        case nil: break
        }
        if SayState.words(text).contains(where: { SayState.clearWords.contains($0) }), programmes.running != nil {
            programmes.running = nil                // "clear" ends the programme, and then clears as always
            showProgramme()
            return nil
        }
        guard let run = programmes.running, let turn = SayProgramme.turn(text),
              let to = SayProgramme.target(turn, at: run.at, count: run.steps.count, state: model.state) else { return nil }
        guard run.steps.indices.contains(to) else {
            log("programme “\(run.name)”: that was the \(to < 0 ? "first" : "last") step")
            return true
        }
        step(to: to)
        return true
    }

    private func step(to: Int) {
        guard var run = programmes.running, run.steps.indices.contains(to) else { return }
        let backwards = to < (programmes.running?.at ?? 0)
        run.at = to
        programmes.running = run
        showProgramme()
        log("programme “\(run.name)” \(to + 1)/\(run.steps.count): \(run.steps[to])")
        perform(run.steps[to])
        if backwards, model.state.deck != nil, model.state.slides > 1 {   // walking back into a set: its last picture first
            var s = model.state
            s.slide = s.slides - 1
            model.show(s)
        }
    }

    private func showProgramme() {
        model.programme = programmes.running?.name
        model.programmeStep = programmes.running?.at ?? 0
        model.programmeSteps = programmes.running?.steps.count ?? 0
    }

    /// What is on the screen, as a line that would bring it back. Nil for an empty screen or a wait.
    private func currentLine() -> String? {
        let s = model.state
        if let deck = s.deck {
            if model.deckTitles.indices.contains(s.slide), model.deckFiles.indices.contains(s.slide) {
                return "8 bit " + SayTVEightBit.title(model.deckFiles[s.slide])
            }
            return "boards " + deck
        }
        if let scene = s.scene, SayStory.names.indices.contains(scene) { return SayStory.names[scene] }
        if let picture = s.picture { return picture.hasPrefix("8-bit room: ") ? nil : "draw " + picture }
        if s.flag != nil { return s.heard.isEmpty ? nil : s.heard }
        if let shape = s.shape { return ([s.color.rawValue] + (s.color2.map { ["and", $0.rawValue] } ?? []) + [shape.rawValue]).joined(separator: " ") }
        return nil
    }

    // MARK: decks (SayTVDecks.swift)

    /// Show the set of boards whose name fits what was said. False when none does.
    @discardableResult
    func openDeck(_ query: String) -> Bool {
        guard let deck = decks.find(query).first else {
            log("no boards fit “\(query)” (\(decks.count) sets looked at)")
            return false
        }
        log("boards “\(query)” → \(deck.name) (\(deck.files.count) pictures)")
        show(deck, heard: query)
        return true
    }

    private func show(_ deck: SayTVDecks.Deck, heard: String, from step: Int? = nil) {
        cameFrom = []
        stepBoards = trail.add("boards", from: step, ["deck": deck.name, "pictures": deck.files.count])
        stepZoom = nil; stepPassage = nil
        paintJob?.cancel()
        var s = SayState()
        s.color = model.state.color
        s.deck = deck.name
        s.slides = deck.files.count
        s.heard = heard
        model.deckFiles = deck.files
        model.deckTitles = []
        model.zoom = nil
        model.show(s)
    }

    // MARK: 8-bit rooms (convey 8bit; SayTVEightBit in SayTVDecks.swift)

    /// "8 bit tesla": show the pixel rooms that fit, best first ("next" goes on to the others).
    /// "make an 8 bit of rain": have convey draw a new one. False when there is nothing to show.
    @discardableResult
    func eightBit(_ ask: SayEightBit.Ask) -> Bool {
        if ask.make {
            guard !ask.name.isEmpty else { log("8-bit: make one of what?"); return false }
            makeRoom(ask.name)
            return true
        }
        let files = rooms.find(ask.name)
        guard !files.isEmpty else {
            log("8-bit: nothing fits “\(ask.name)” (\(rooms.count) rooms known). Say “make an 8 bit of \(ask.name)” to draw one.")
            return false
        }
        log("8-bit “\(ask.name)” → \(files.count) rooms, first: \(SayTVEightBit.title(files[0]))")
        showRooms(files, heard: ask.name)
        return true
    }

    private func showRooms(_ files: [String], heard: String) {
        paintJob?.cancel()
        var s = SayState()
        s.color = model.state.color
        s.deck = "8-bit rooms"
        s.slides = files.count
        s.heard = heard
        model.deckFiles = files
        model.deckTitles = files.map { "8\u{2011}bit · " + SayTVEightBit.title($0) }   // a hyphen the badge does not turn into a space
        model.show(s)
    }

    /// The wait goes on screen at once; the room replaces it when convey has drawn it (about a minute).
    private func makeRoom(_ topic: String) {
        let waiting = "8-bit room: " + topic
        var s = SayState()
        s.color = model.state.color
        s.picture = waiting
        s.heard = waiting
        paintJob?.cancel()
        roomJob?.terminate()
        model.show(s)
        model.image = nil
        model.pictureProblem = nil
        log("8-bit: asking convey to draw “\(topic)”")
        roomJob = rooms.make(topic) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let path):
                self.log("8-bit: convey drew \(path)")
                if self.model.state.picture == waiting { self.showRooms([path], heard: topic) }   // not if you moved on meanwhile
            case .failure(let problem):
                self.log("8-bit: \(problem.why)")
                if self.model.state.picture == waiting { self.model.pictureProblem = problem.why }
            }
        }
    }

    // MARK: pictures

    /// Show the prompt at once, then the picture when the generator has made it.
    func draw(_ prompt: String) {
        var s = SayState()
        s.color = model.state.color
        s.picture = prompt
        s.heard = prompt
        model.show(s)
        model.image = nil
        model.pictureProblem = nil
        paintJob?.cancel()
        if let word = memory.drew(prompt) { log("learned: “\(word)” also means “piirrä”") }
        paintJob = Task { @MainActor [weak self] in
            guard let self else { return }
            switch self.memory.read(prompt) {
            case .ready(let english):
                if english != prompt { self.log("picture words in English: “\(english)”") }
                await self.paint(english, for: prompt)
            case .needsHelp(let best, let unknown):
                self.log("does not know: \(unknown.joined(separator: ", ")) → asking PCC")
                self.memory.miss("unknown-words", prompt, unknown.joined(separator: ", "))
                let question = Task { @MainActor in await self.learn(prompt) }     // goes on even if you ask for something else
                let quick = await Self.within(seconds: 4, question)
                if let quick { await self.paint(quick, for: prompt); return }
                // Too slow, or no answer: draw what the word list makes of it now…
                await self.paint(best, for: prompt)
                // …and draw it again, properly, if the answer still comes while it is on the screen.
                if let late = await question.value, late != best, !Task.isCancelled, self.model.state.picture == prompt {
                    self.log("better words arrived, drawing again: “\(late)”")
                    await self.paint(late, for: prompt)
                }
            }
        }
    }

    @MainActor private func paint(_ english: String, for prompt: String) async {
        do {
            let image = try await SayTVPainter.paint(english)
            if model.state.picture == prompt {
                model.pictureProblem = nil
                withAnimation(.easeOut(duration: 0.6)) { model.image = image }
            }
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled else { return }
            log("could not draw “\(english)”: \(error)")
            memory.miss("picture-failed", prompt, "\(english): \(error)")
            if model.state.picture == prompt, model.image == nil { model.pictureProblem = SayTVPainter.explain(error) }
        }
    }

    // MARK: learning (SayTVLearning.swift)

    private var asking: Set<String> = []

    /// Ask PCC what a sentence means and remember it. Nil when there was no answer; that is logged
    /// and the sentence waits for the next try.
    @MainActor private func learn(_ prompt: String) async -> String? {
        let key = SayTVMemory.key(prompt)
        guard asking.insert(key).inserted else { return nil }
        defer { asking.remove(key) }
        do {
            let answer = try await SayTVTeacher.ask(prompt)
            let new = memory.remember(prompt, answer)
            log("learned “\(prompt)” = “\(answer.english)”" + (new.isEmpty ? "" : " · new words: " + new.joined(separator: ", ")))
            return answer.english
        } catch {
            let why = (error as? SayTVTeacher.Failed)?.why ?? "\(error)"
            log("PCC did not answer: \(why)")
            memory.miss("pcc-no-answer", prompt, why)
            memory.couldNotAsk(prompt)
            return nil
        }
    }

    /// Ask again about what is still waiting, one at a time; stop at the first failure (the Mini is away).
    private func retryWaiting() {
        Task { @MainActor [weak self] in
            for prompt in self?.memory.toRetry ?? [] {
                guard let self, await self.learn(prompt) != nil else { return }
            }
        }
    }

    /// The task's value if it is there in time, else nil. The task itself keeps running.
    private static func within(seconds: Double, _ task: Task<String?, Never>) async -> String? {
        await withCheckedContinuation { (done: CheckedContinuation<String?, Never>) in
            let once = Once(done)
            Task { once.resume(await task.value) }
            Task { try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9)); once.resume(nil) }
        }
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: CheckedContinuation<String?, Never>?
        init(_ c: CheckedContinuation<String?, Never>) { waiting = c }
        func resume(_ value: String?) {
            lock.lock(); let c = waiting; waiting = nil; lock.unlock()
            c?.resume(returning: value)
        }
    }

    // MARK: HTTP routes of the Mac app (bin/saytv)

    private static func json(_ o: [String: String]) -> String {
        (try? JSONSerialization.data(withJSONObject: o)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    private func route(_ raw: String) -> String? {
        guard let req = SayHTTP.parse(raw) else { return nil }
        switch req.path {
        case "/say":                               // "boards <name>" needs the Mac's files; the rest falls through
            if let took = zoomHears(req.query["text"] ?? "") {
                return SayHTTP.response(!took ? "{\"error\":\"zoom needs a board on the screen\"}" : model.zoom == nil ? model.state.json : "{\"zoom\":\"open\"}")
            }
            if let took = programmeHears(req.query["text"] ?? "") {
                return SayHTTP.response(took ? model.state.json : "{\"error\":\"no programme fits that, or nothing to add\"}")
            }
            if let ask = SayEightBit.ask(req.query["text"] ?? "") {
                return SayHTTP.response(eightBit(ask) ? model.state.json : "{\"error\":\"no 8-bit room fits that; say make an 8 bit of it\"}")
            }
            guard let q = SayDeck.query(req.query["text"] ?? "") ?? SayDeck.bare(req.query["text"] ?? "", in: decks.names()) else { return nil }
            return SayHTTP.response(openDeck(q) ? model.state.json : "{\"error\":\"no boards fit that\"}")
        case "/select":                            // mark a part of the board: fractions of the picture, origin top left
            let q = req.query
            if let x = q["x"].flatMap(Double.init), let y = q["y"].flatMap(Double.init), let w = q["w"].flatMap(Double.init), let h = q["h"].flatMap(Double.init) {
                model.selection = CGRect(x: x, y: y, width: w, height: h)
            } else { model.selection = nil }
            return SayHTTP.response("{\"selected\":\(model.selection != nil)}")
        case "/press":                             // a real key event through the app's own queue: right, left, up, down, esc, return
            let codes: [String: UInt16] = ["space": 49, "right": 124, "left": 123, "up": 126, "down": 125, "esc": 53, "return": 36]
            guard let code = codes[req.query["k"] ?? ""], let window = NSApp.windows.first(where: { $0.canBecomeMain }),
                  let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                               windowNumber: window.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)
            else { return SayHTTP.response("{\"error\":\"no such key\"}") }
            NSApp.postEvent(event, atStart: false)
            return SayHTTP.response("{\"pressed\":true}")
        case "/key":                               // as if → (right), ← (left) was pressed
            key(req.query["k"] == "left" ? "previous" : "next")
            return SayHTTP.response(model.state.json)
        case "/passage":                           // the passage that is open whole, as text; ?id= opens one
            if let id = req.query["id"], req.query["from"] == "desk" {      // "Show on the TV", pressed on the graph page
                let left = SayTVTrail.desk()
                model.zoom = nil; stepBoards = left.flatMap { $0.today ? $0.id : nil }; stepZoom = nil; stepPassage = nil
                openPassage(id, desk: true)
            } else if let id = req.query["id"] { openPassage(id.isEmpty ? nil : id) }
            guard let p = model.passage else { return SayHTTP.response("{\"passage\":null}") }
            return SayHTTP.response(Self.json(["id": p.id, "words": p.words, "before": String(p.before.suffix(200)), "after": String(p.after.prefix(200)),
                                               "places": p.places.joined(separator: "\n"), "previous": p.previous ?? "", "next": p.next ?? "",
                                               "near": p.near.map(\.id).joined(separator: " "), "busy": "\(p.busy)", "problem": p.problem ?? ""]))
        case "/zoom":                              // what zoom found, as text
            guard let z = model.zoom else { return SayHTTP.response("{\"zoom\":null}") }
            return SayHTTP.response(Self.json(["text": z.text, "busy": "\(z.busy)", "problem": z.problem ?? "", "at": "\(z.at)", "about": z.about, "asking": "\(z.asking)",
                                               "boards": z.boards.map { "\($0.name) (\($0.pictures))" }.joined(separator: "\n"),
                                               "quotes": z.quotes.map { "\($0.id) \($0.who): \($0.words)" }.joined(separator: "\n")]))
        case "/trail":                             // where you went today, as a tree
            return SayHTTP.response(Self.json(["trail": SayTVTrail.tree(), "file": SayTVTrail.file().path]))
        case "/programmes":                        // the saved running orders, and the one that is on
            var o = ["programmes": programmes.names.joined(separator: "\n")]
            if let run = programmes.running { o["running"] = "\(run.name) \(run.at + 1)/\(run.steps.count): \(run.steps[run.at])" }
            return SayHTTP.response(Self.json(o))
        case "/rooms":                             // which 8-bit rooms a name would find, best first
            let names = rooms.find(req.query["q"] ?? "").prefix(40).map(SayTVEightBit.title)
            return SayHTTP.response(Self.json(["rooms": names.joined(separator: "\n")]))
        case "/decks":                             // which sets a name would find, best first
            let names = decks.find(req.query["q"] ?? "", limit: 8).map { "\($0.name) (\($0.files.count))" }
            return SayHTTP.response(Self.json(["decks": names.joined(separator: "\n")]))
        case "/draw":
            guard let prompt = req.query["prompt"], !prompt.isEmpty else { return SayHTTP.response("{\"error\":\"no prompt\"}") }
            draw(prompt)
            return SayHTTP.response(model.state.json)
        case "/snapshot":
            // The canvas as it is now, written to a PNG (works when the window is covered).
            guard let path = req.query["path"] else { return SayHTTP.response("{\"error\":\"no path\"}") }
            let model = self.model
            let tiff = MainActor.assumeIsolated {      // requests are handled on the main queue
                ImageRenderer(content: SayTVView(model: model).frame(width: 1920, height: 1080)).nsImage?.tiffRepresentation
            }
            guard let tiff,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]),
                  (try? png.write(to: URL(fileURLWithPath: path))) != nil
            else { return SayHTTP.response("{\"error\":\"could not write\"}") }
            return SayHTTP.response("{\"written\":true}")
        case "/storyshot":                         // the story's web view as it looks now, to a PNG
            guard let path = req.query["path"] else { return SayHTTP.response("{\"error\":\"no path\"}") }
            MainActor.assumeIsolated { StoryStage.shared.snapshot(to: path) }
            return SayHTTP.response("{\"started\":true}")
        case "/storyjs":                           // run a line of JavaScript in the story page (for checking it)
            let js = req.query["js"] ?? ""
            MainActor.assumeIsolated { StoryStage.shared.web.evaluateJavaScript(js) { _, _ in } }
            return SayHTTP.response("{\"ran\":true}")
        case "/type":                              // as if typed into the window
            model.typed?(req.query["text"] ?? "")
            return SayHTTP.response(model.state.json)
        case "/log":
            let lines = events.map { "\"" + $0.replacingOccurrences(of: "\\", with: "").replacingOccurrences(of: "\"", with: "'") + "\"" }
            return SayHTTP.response("{\"log\":[" + lines.joined(separator: ",") + "]}")
        case "/learned":
            return SayHTTP.response(Self.json(["report": memory.report]))
        case "/fix":
            guard let from = req.query["from"], let to = req.query["to"], !SayTVMemory.key(from).isEmpty, !to.isEmpty
            else { return SayHTTP.response("{\"error\":\"needs from and to\"}") }
            memory.fix(from, to)
            log("fixed by you: “\(from)” = “\(to)”")
            return SayHTTP.response(Self.json(["fixed": SayTVMemory.key(from), "to": to]))
        case "/forget":
            let gone = memory.forget(req.query["what"] ?? "")
            return SayHTTP.response("{\"forgotten\":\(gone)}")
        case "/lang":
            if let code = req.query["set"] { ear.setLanguage(code) }
            return SayHTTP.response("{\"language\":\"\(ear.active)\"}")
        case "/status":
            let m = model.meter
            var line = m.problem ?? "listening (\(m.language == "fi" ? "suomi" : "English"))"
            line += model.tvNames.isEmpty ? " · no SayTV app on a TV in sight" : " · drawing on: " + model.tvNames.joined(separator: ", ")
            if model.state.picture != nil {
                line += model.image != nil ? " · picture shown" : " · picture: " + (model.pictureProblem ?? "being drawn")
            }
            return SayHTTP.response("{\"status\":\"\(line.replacingOccurrences(of: "\"", with: "'"))\"}")
        case "/screen":
            let window = NSApp.windows.first(where: { $0.canBecomeMain })
            if req.query["home"] == "1", let window, window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil) }
            if req.query["tv"] == "1" { placeWindow() }
            let screens = NSScreen.screens.map { "\"\($0.localizedName)\"" }.joined(separator: ",")
            let full = window?.styleMask.contains(.fullScreen) ?? false
            return SayHTTP.response("{\"screens\":[\(screens)],\"window_on\":\"\(window?.screen?.localizedName ?? "")\",\"fullscreen\":\(full)}")
        default:
            return nil
        }
    }

    // MARK: the AirPlay display

    // When a second screen appears (an Apple TV over AirPlay), the window goes there, full
    // screen. When it goes away, the window comes back.
    private func watchScreens() {
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self?.placeWindow() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in self?.placeWindow() }
    }

    /// AirPlay connects as a MIRROR of the Mac's screen. Turn it into a separate display
    /// (public CoreGraphics call, same as "Use As Separate Display"). True when it changed something.
    private func unmirror() -> Bool {
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 8)
        guard CGGetOnlineDisplayList(8, &ids, &count) == .success, count > 1 else { return false }
        let online = ids.prefix(Int(count))
        guard online.contains(where: { CGDisplayIsInMirrorSet($0) != 0 }) else { return false }
        var config: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&config) == .success else { return false }
        for id in online { CGConfigureDisplayMirrorOfDisplay(config, id, kCGNullDirectDisplay) }
        return CGCompleteDisplayConfiguration(config, .forSession) == .success
    }

    private func placeWindow() {
        if unmirror() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.placeWindow() }
            return
        }
        guard let w = NSApp.windows.first(where: { $0.canBecomeMain }) else { return }
        let external = NSScreen.screens.first { screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            else { return false }
            return CGDisplayIsBuiltin(id) == 0
        }
        let full = w.styleMask.contains(.fullScreen)
        if let external {
            guard w.screen != external else {
                if !full { w.toggleFullScreen(nil) }
                return
            }
            if full {                       // leave full screen first, then move on the next pass
                w.toggleFullScreen(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.placeWindow() }
                return
            }
            w.setFrame(external.frame.insetBy(dx: 100, dy: 100), display: true)
            w.orderFrontRegardless()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { w.toggleFullScreen(nil) }
        } else if full {
            w.toggleFullScreen(nil)
        }
    }
}

/// Apple's on-device image generator (Image Playground, macOS 15.4+, Apple Intelligence on).
enum SayTVPainter {
    struct Unavailable: Error { let why: String }

    @MainActor static func paint(_ prompt: String) async throws -> CGImage {
        guard #available(macOS 15.4, *) else { throw Unavailable(why: "Pictures need macOS 15.4 or later.") }
        do {
            return try await generate(prompt)
        } catch let error as ImageCreator.Error where "\(error)".contains("backgroundCreationForbidden") {
            // The generator only works for the app in front. You asked aloud, so come forward and try once more.
            NSApp.activate(ignoringOtherApps: true)
            try await Task.sleep(nanoseconds: 600_000_000)
            return try await generate(prompt)
        }
    }

    @available(macOS 15.4, *)
    @MainActor private static func generate(_ prompt: String) async throws -> CGImage {
        let creator = try await ImageCreator()
        let styles = creator.availableStyles
        guard let style = styles.first(where: { $0 == .illustration }) ?? styles.first else {
            throw Unavailable(why: "No picture style is available on this Mac.")
        }
        for try await created in creator.images(for: [.text(prompt)], style: style, limit: 1) {
            return created.cgImage
        }
        throw Unavailable(why: "The generator returned no picture.")
    }

    static func explain(_ error: Error) -> String {
        if let u = error as? Unavailable { return u.why }
        let text = "\(error)"
        if text.contains("notSupported") { return "This Mac cannot generate pictures." }
        if text.contains("unavailable") { return "Picture generation is off: switch on Apple Intelligence in System Settings." }
        if text.contains("backgroundCreationForbidden") { return "Click the SayTV window, then ask again: it can only draw while it is in front." }
        if text.contains("creationFailed") || text.contains("unsupportedLanguage") { return "The generator could not draw that. Try other words: it knows English best." }
        return "Could not draw that (\(text))."
    }
}
#endif
