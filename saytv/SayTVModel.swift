// SayTVModel — what the screen shows, on the Mac and on the Apple TV.
// The Mac-only machinery (listening, drawing pictures, sending to TVs, the AirPlay
// window) lives in SayTVMac.swift and drives this model.
//
// FEATURE-CARD >> features/saytv.feature
import SwiftUI
import Observation

/// The live microphone read-out. Its own object, so the level changing many times a
/// second redraws only the small badge that shows it, never the picture.
@Observable final class EarMeter {
    var listening = false
    var level: Float = 0
    var partial = ""
    var language = "en"
    var problem: String? = nil
}

/// What zooming into a part of a board found (SayTVZoom.swift on the Mac).
struct SayZoomFound {
    struct Quote: Identifiable {
        let id: String; let who: String; let title: String; let words: String
        /// Gemini's line on how it bears on the marked part, when Gemini was asked.
        var why = ""
    }
    struct Board: Identifiable { let name: String; let pictures: Int; var id: String { name } }
    var crop: CGImage?
    /// The words looked for: read from the marked part, or said.
    var text = ""
    var boards: [Board] = []
    var quotes: [Quote] = []
    /// Which quote is on the screen, large.
    var at = 0
    /// What Gemini makes of the marked part, when it was asked; and whether it is being asked now.
    var about = ""
    var asking = false
    /// Still looking: boards come first, the archive a few seconds later.
    var busy = true
    var problem: String? = nil
}

/// One passage of the Xanadu archive, whole: the words in their page, where they stand, and the
/// ways on from it (the ZigZag rows it stands in).
struct SayPassage {
    var id: String
    var who = ""
    var title = ""
    var words = ""
    var source = ""
    var before = ""
    var after = ""
    /// Every file the words stand in: "original text · name.txt · lines 4192–4195".
    var places: [String] = []
    /// The passages before and after it in that person's ledger, and where it is in it.
    var previous: String? = nil
    var next: String? = nil
    var at = 0
    var of = 0
    /// Passages of others with the same uncommon words (a hint from the computer, not a claim).
    var near: [SayZoomFound.Quote] = []
    var remarks: [String] = []
    /// Board sets about this person and these words, to go on to.
    var boards: [SayZoomFound.Board] = []
    var busy = true
    var problem: String? = nil
}

@Observable final class SayTVModel {
    var state = SayState()
    /// The generated picture for `state.picture`, once it is ready.
    var image: CGImage? = nil
    /// The pictures of the deck on screen (state.deck), in order: full paths.
    var deckFiles: [String] = []
    /// A name for each of those pictures when they are not one set (8-bit rooms); else empty.
    var deckTitles: [String] = []
    /// The running order being walked through, as shown in the corner ("demo", step 2 of 5), or nil.
    var programme: String? = nil
    var programmeStep = 0
    var programmeSteps = 0
    /// The part of the board that is marked, in fractions of the picture (0…1), or nil.
    var selection: CGRect? = nil
    /// What "zoom" found about it, shown over the board; nil when not zoomed in.
    var zoom: SayZoomFound? = nil
    /// Mac driver hooks for the zoom button and its list.
    @ObservationIgnored var onZoom: (() -> Void)?
    @ObservationIgnored var onZoomPick: ((Int) -> Void)?
    /// A passage opened whole from the zoom screen, or nil; and the hook that opens one by its number.
    var passage: SayPassage? = nil
    @ObservationIgnored var onPassage: ((String?) -> Void)?
    /// How many found quotes stand side by side on the zoom screen (1 to 3). Kept between runs.
    var zoomColumns: Int = max(1, min(3, UserDefaults.standard.object(forKey: "zoomColumns") as? Int ?? 3)) {
        didSet { UserDefaults.standard.set(zoomColumns, forKey: "zoomColumns") }
    }
    @ObservationIgnored var onZoomStep: ((Int) -> Void)?
    @ObservationIgnored var onPassageBoard: ((Int) -> Void)?
    @ObservationIgnored var onZoomClose: (() -> Void)?
    @ObservationIgnored var onGemini: (() -> Void)?
    /// Why a picture could not be made, shown under the prompt.
    var pictureProblem: String? = nil
    /// Names of the SayTV apps on Apple TVs this Mac is drawing on.
    var tvNames: [String] = []
    let meter = EarMeter()

    @ObservationIgnored let server = SayTVServer()
    @ObservationIgnored var serverStatus = "starting…"
    /// Mac driver hooks: extra HTTP routes, and "the picture changed" (to copy it to TVs).
    @ObservationIgnored var route: ((String) -> String?)?
    @ObservationIgnored var onShow: ((SayState) -> Void)?
    @ObservationIgnored var driver: AnyObject?
    /// Typed text (Mac): a shape, a flag, or a picture to draw.
    @ObservationIgnored var typed: ((String) -> Void)?

    @ObservationIgnored private var started = false

    func start() {
        guard !started else { return }
        started = true
        server.onStatus = { [weak self] s in self?.serverStatus = s }
        server.onRequest = { [weak self] raw in
            guard let self else { return SayHTTP.response("{}") }
            if let reply = self.route?(raw) { return reply }
            var s = self.state
            let (reply, _) = SayHTTP.handle(raw, state: &s)
            self.show(s)
            return reply
        }
        server.start()
        #if os(macOS)
        let mac = SayTVMac(model: self)
        driver = mac
        mac.start()
        #endif
    }

    /// Apply spoken or typed text. True when it meant something.
    @discardableResult
    func hear(_ text: String) -> Bool {
        var s = state
        s.apply(text)
        show(s)
        return !SayState.understood(text).isEmpty
    }

    /// Once per finished sentence or typed line: "next" / "back" in the story, a stir in its last scene.
    @discardableResult
    func once(_ text: String) -> Bool {
        var s = state
        let did = s.applyOnce(text)
        show(s)
        return did
    }

    func show(_ s: SayState) {
        guard s != state else { return }
        if s.picture != state.picture { image = nil; pictureProblem = nil }
        if s.deck != state.deck || s.slide != state.slide { selection = nil }
        zoom = nil
        passage = nil
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { state = s }
        onShow?(s)
    }
}
