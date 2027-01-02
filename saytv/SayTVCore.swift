// SayTVCore — the pure logic of SayTV: spoken words → what the TV shows.
// No UI, no network: compiled into the tvOS app, the Mac preview and the tests.
//
// FEATURE-CARD >> features/saytv.feature
import Foundation

enum SayShape: String, CaseIterable {
    case circle, square, triangle, star, heart, diamond, hexagon, rectangle, oval, pentagon, cross

    /// Other words people say for the same shape.
    static let synonyms: [String: SayShape] = [
        "circle": .circle, "circles": .circle, "ring": .circle, "dot": .circle, "ball": .circle,
        "square": .square, "squares": .square, "box": .square,
        "triangle": .triangle, "triangles": .triangle,
        "star": .star, "stars": .star,
        "heart": .heart, "hearts": .heart,
        "diamond": .diamond, "diamonds": .diamond,
        "hexagon": .hexagon, "hexagons": .hexagon,
        // Finnish
        "ympyrä": .circle, "ympyrän": .circle, "pallo": .circle, "rengas": .circle,
        "neliö": .square, "neliön": .square, "laatikko": .square,
        "kolmio": .triangle, "kolmion": .triangle,
        "tähti": .star, "tähden": .star,
        "sydän": .heart, "sydämen": .heart,
        "timantti": .diamond, "timantin": .diamond, "salmiakki": .diamond,
        "kuusikulmio": .hexagon, "kuusikulmion": .hexagon,
        "rectangle": .rectangle, "rectangles": .rectangle, "suorakulmio": .rectangle, "suorakaide": .rectangle,
        "oval": .oval, "ellipse": .oval, "soikio": .oval, "ellipsi": .oval,
        "pentagon": .pentagon, "viisikulmio": .pentagon,
        "cross": .cross, "plus": .cross, "risti": .cross, "plussa": .cross,
    ]

    /// Finnish words change their endings ("kolmioon", "ympyrää", "tähdet"): a word that
    /// starts with one of these stems is that shape.
    static let stems: [(String, SayShape)] = [
        ("suorakulmio", .rectangle), ("kuusikulmio", .hexagon), ("viisikulmio", .pentagon),
        ("ympyrä", .circle), ("ympyrö", .circle), ("neliö", .square), ("kolmio", .triangle),
        ("tähde", .star), ("tähti", .star), ("sydäm", .heart), ("sydän", .heart),
        ("timant", .diamond), ("soikio", .oval), ("risti", .cross),
    ]

    static func named(_ word: String) -> SayShape? {
        synonyms[word] ?? stems.first { word.hasPrefix($0.0) }?.1
    }
}

enum SayColor: String, CaseIterable {
    case white, red, green, blue, yellow, orange, purple, pink, brown, gray, turquoise, black

    static let words: [String: SayColor] = {
        var w = Dictionary(uniqueKeysWithValues: allCases.map { ($0.rawValue, $0) })
        // Finnish
        w.merge(["valkoinen": .white, "punainen": .red, "vihreä": .green, "sininen": .blue,
                 "keltainen": .yellow, "oranssi": .orange, "violetti": .purple, "liila": .purple,
                 "pinkki": .pink, "vaaleanpunainen": .pink,
                 "lila": .purple, "lilla": .purple, "purppura": .purple, "violet": .purple, "lilac": .purple,
                 "ruskea": .brown, "harmaa": .gray, "grey": .gray, "turkoosi": .turquoise, "cyan": .turquoise,
                 "vaaleansininen": .turquoise, "musta": .black, "mustan": .black]) { a, _ in a }
        return w
    }()

    /// Finnish colour words also change their endings ("punaisen", "sinistä", "vihreää").
    static let stems: [(String, SayColor)] = [
        ("valkoi", .white), ("punai", .red), ("vihre", .green), ("sinin", .blue), ("sinis", .blue),
        ("keltai", .yellow), ("oranssi", .orange), ("violet", .purple), ("pinki", .pink), ("vaaleanpunai", .pink),
        ("lila", .purple), ("liila", .purple), ("lilla", .purple), ("purppura", .purple), ("ruskea", .brown), ("ruskei", .brown),
        ("harmaa", .gray), ("turkoos", .turquoise), ("vaaleansini", .turquoise),
    ]

    static func named(_ word: String) -> SayColor? {
        words[word] ?? stems.first { word.hasPrefix($0.0) }?.1
    }
}

/// Country and language names → flag. Saying "suomi" or "englanti" shows the flag
/// (and, on the Mac, also switches the listening language).
enum SayFlag {
    static let words: [String: String] = [
        "suomi": "🇫🇮", "finnish": "🇫🇮", "finish": "🇫🇮", "finland": "🇫🇮", "suomalainen": "🇫🇮", "suomeksi": "🇫🇮", "suomea": "🇫🇮", "suomen": "🇫🇮",
        "englanti": "🇬🇧", "english": "🇬🇧", "england": "🇬🇧", "englanniksi": "🇬🇧", "englantia": "🇬🇧", "britannia": "🇬🇧", "britain": "🇬🇧",
        "ruotsi": "🇸🇪", "sweden": "🇸🇪", "swedish": "🇸🇪",
        "norja": "🇳🇴", "norway": "🇳🇴", "tanska": "🇩🇰", "denmark": "🇩🇰",
        "viro": "🇪🇪", "estonia": "🇪🇪", "islanti": "🇮🇸", "iceland": "🇮🇸",
        "saksa": "🇩🇪", "germany": "🇩🇪", "german": "🇩🇪",
        "ranska": "🇫🇷", "france": "🇫🇷", "french": "🇫🇷",
        "italia": "🇮🇹", "italy": "🇮🇹", "espanja": "🇪🇸", "spain": "🇪🇸",
        "japani": "🇯🇵", "japan": "🇯🇵", "amerikka": "🇺🇸", "america": "🇺🇸", "yhdysvallat": "🇺🇸",
    ]
}

/// The visual story "This is planet Earth" (saytv/stories/earth): ten scenes, each opened by a word.
/// On the Mac the story is a web page shown in the window; these words steer it.
enum SayStory {
    static let sceneCount = 10
    /// Words that open a scene whenever they are heard.
    static let words: [String: Int] = [
        "earth": 0, "planet": 0, "world": 0, "globe": 0, "story": 0, "maapallo": 0, "maailma": 0, "planeetta": 0, "tarina": 0,
        "atmosphere": 1, "air": 1, "sky": 1, "ilmakehä": 1, "ilma": 1, "taivas": 1,
        "rain": 2, "raining": 2, "rains": 2, "water": 2, "sade": 2, "sataa": 2, "vesi": 2, "vettä": 2,
        "cloud": 3, "clouds": 3, "storm": 3, "pilvi": 3, "pilvet": 3, "myrsky": 3,
        "lightning": 4, "thunder": 4, "bolt": 4, "bolts": 4, "salama": 4, "salamat": 4, "ukkonen": 4,
        "measured": 5, "measure": 5, "measurements": 5, "mitattu": 5, "mittaus": 5,
        "electricity": 6, "engineer": 6, "telephone": 6, "radio": 6, "sähkö": 6, "insinööri": 6, "puhelin": 6,
        "earthquake": 7, "earthquakes": 7, "veins": 7, "vein": 7, "dowsing": 7, "underground": 7,
        "maanjäristys": 7, "vesisuoni": 7, "vesisuonet": 7, "suoni": 7, "taikavarpu": 7, "varpu": 7,
        "drop": 8, "droplet": 8, "raindrop": 8, "voltage": 8, "pisara": 8, "tippa": 8, "jännite": 8,
        "swirl": 9, "vortex": 9, "whirlpool": 9, "stir": 9, "spin": 9, "glass": 9,
        "pyörre": 9, "pyöritä": 9, "sekoita": 9, "lasi": 9,
    ]
    /// One plain word for each scene, in order (what a programme writes down for "this scene").
    static let names = ["earth", "atmosphere", "rain", "cloud", "lightning", "measured", "electricity", "veins", "drop", "swirl"]
    /// Words that mean a scene only while the story is on the screen (otherwise "Suomi" is a flag).
    static let insideWords: [String: Int] = ["finland": 5, "suomi": 5, "finnish": 5, "finish": 5, "suomessa": 5, "suomen": 5]
    static let stems: [(String, Int)] = [
        ("maapallo", 0), ("ilmakehä", 1), ("satee", 2), ("pilve", 3), ("salam", 4), ("ukkos", 4),
        ("sähkö", 6), ("maanjäristy", 7), ("vesisuon", 7), ("pisar", 8), ("pyörte", 9), ("pyörre", 9),
    ]
    static let nextWords: Set<String> = ["next", "forward", "onward", "seuraava", "eteenpäin", "jatka"]
    static let backWords: Set<String> = ["back", "previous", "takaisin", "edellinen"]

    /// The scene a word asks for (nil: none). `inside` is true while the story is on screen.
    static func scene(for w: String, inside: Bool) -> Int? {
        if let s = words[w] ?? stems.first(where: { w.hasPrefix($0.0) })?.1 { return s }
        return inside ? insideWords[w] : nil
    }
}

/// Decks: sets of pictures (whiteboards) that SayTV presents. "boards zirbes gravity" opens the
/// set whose folder name fits best. The folders themselves are found by the Mac (SayTVDecks.swift).
enum SayDeck {
    static let openWords: Set<String> = ["boards", "board", "whiteboard", "whiteboards", "deck", "slides", "presentation", "keynote",
                                         "taulut", "taulu", "esitys", "diat"]
    static let fillers: Set<String> = ["a", "an", "the", "me", "us", "of", "on", "about", "for", "from", "please", "show", "open",
                                       "näytä", "avaa", "aiheesta"]
    static let firstWords: Set<String> = ["first", "beginning", "ensimmäinen", "alkuun"]
    static let lastWords: Set<String> = ["last", "viimeinen", "loppuun"]

    /// "show me the boards about zirbes gravity" → "zirbes gravity". Nil when no deck is asked for.
    static func query(_ text: String) -> String? {
        let w = SayState.words(text)
        guard let i = w.lastIndex(where: { openWords.contains($0) }) else { return nil }
        let rest = w[(i + 1)...].filter { !fillers.contains($0) }
        return rest.isEmpty ? nil : rest.joined(separator: " ")
    }

    /// A name on its own, with no "boards" before it: "zirbes", "lloyd zirbes", "zirbes gravity". It counts
    /// when the line is short, asks for no drawing, holds no word SayTV already knows (red, star, earth…),
    /// and one of its words of four letters or more is a whole word of a board set's name. Nil otherwise.
    static func bare(_ text: String, in names: [String], atMost: Int = 4) -> String? {
        guard query(text) == nil, SayState.imagePrompt(text) == nil, SayState.understood(text).isEmpty else { return nil }
        let w = SayState.words(text).filter { !fillers.contains($0) }
        guard (1...atMost).contains(w.count) else { return nil }
        var known: Set<String> = []
        for name in names { known.formUnion(SayState.words(name)) }
        guard w.contains(where: { $0.count >= 4 && known.contains($0) }) else { return nil }
        return w.joined(separator: " ")
    }

    /// Indexes of the names that fit the query, best first. A name fits when a word of the query
    /// is in it, or starts one of its words (speech rarely gets a rare name exactly right, so three
    /// shared first letters count for a little). Names that share nothing are left out.
    static func ranked(_ query: String, in names: [String]) -> [Int] {
        let q = SayState.words(query)
        guard !q.isEmpty else { return [] }
        var scored: [(Int, Double)] = []
        for (i, name) in names.enumerated() {
            let n = SayState.words(name)
            var score = 0.0
            for word in q {
                if n.contains(word) { score += 3 }
                else if word.count >= 3, n.contains(where: { $0.hasPrefix(word) || (word.hasPrefix($0) && $0.count >= 4) }) { score += 2 }
                else if word.count >= 4, n.contains(where: { $0.count >= 4 && $0.prefix(3) == word.prefix(3) }) { score += 0.5 }
            }
            guard score >= 2 else { continue }
            scored.append((i, score - Double(n.count) * 0.01))     // of two equal fits, the shorter name
        }
        return scored.sorted { $0.1 > $1.1 }.map(\.0)
    }
}

/// Zoom: mark a part of the board on screen and ask for more about it. "zoom" looks at the marked
/// part (or the whole board); "zoom into zirbes" asks with those words instead. What comes back is
/// found by the Mac (SayTVZoom.swift): other boards, and passages from the Xanadu archive.
enum SayZoom {
    static let words: Set<String> = ["zoom", "zoomaa", "zoomi", "lähennä", "tarkenna", "enhance"]
    static let outWords: Set<String> = ["out", "ulos", "pois", "loitonna"]
    static let fillers: Set<String> = SayDeck.fillers.union(["in", "into", "to", "this", "that", "it", "here", "more", "tähän", "tuohon", "sisään", "lisää"])
    static let numbers: [String: Int] = ["1": 0, "one": 0, "yksi": 0, "ykkönen": 0, "2": 1, "two": 1, "kaksi": 1, "kakkonen": 1,
                                         "3": 2, "three": 2, "kolme": 2, "kolmonen": 2, "4": 3, "four": 3, "neljä": 3, "nelonen": 3,
                                         "5": 4, "five": 4, "viisi": 4, "vitonen": 4, "6": 5, "six": 5, "kuusi": 5, "kutonen": 5]
    /// Words too common to say what a board is about.
    static let common: Set<String> = ["with", "from", "that", "this", "their", "they", "them", "have", "were", "been", "which", "what", "when",
                                      "where", "very", "than", "then", "into", "same", "each", "other", "also", "only", "more", "most", "some",
                                      "such", "these", "those", "there", "about", "between", "through", "board", "actual", "clearly"]

    /// Nil when zoom is not asked for. Else the words to look for; empty = what is marked on the screen.
    static func ask(_ text: String) -> String? {
        let w = SayState.words(text)
        guard let i = w.lastIndex(where: { words.contains($0) }) else { return nil }
        return w[(i + 1)...].filter { !fillers.contains($0) && !outWords.contains($0) }.joined(separator: " ")
    }

    /// "go on from the desk" / "jatka pöydältä": open what was last open on the graph page at the desk.
    static let deskWords: Set<String> = ["desk", "pöydältä", "työpöydältä"]
    static let onWords: Set<String> = ["continue", "on", "from", "jatka", "jatketaan"]
    static func desk(_ text: String) -> Bool {
        let w = SayState.words(text)
        return w.count <= 7 && w.contains { deskWords.contains($0) } && w.contains { onWords.contains($0) }
    }

    /// "zoom out" / "zoomaa ulos": close it.
    static func out(_ text: String) -> Bool {
        let w = SayState.words(text)
        guard let i = w.lastIndex(where: { words.contains($0) }) else { return false }
        return w[(i + 1)...].contains { outWords.contains($0) }
    }

    /// "the whole page" / "koko sivu": the quote on screen with the page around it.
    static let wholeWords: Set<String> = ["whole", "page", "context", "around", "source", "koko", "sivu", "yhteys", "lähde"]
    /// "gemini" / "ask gemini": let Gemini read the marked part and choose the passages (this leaves the Mac).
    static let geminiWords: Set<String> = ["gemini", "geminiltä"]
    static func whole(_ text: String) -> Bool { SayState.words(text).contains { wholeWords.contains($0) } }
    static func gemini(_ text: String) -> Bool { SayState.words(text).contains { geminiWords.contains($0) } }

    /// "three columns" / "kaksi palstaa": how many quotes stand side by side (1 to 3). Nil when not asked.
    static let columnWords: Set<String> = ["column", "columns", "palsta", "palstaa", "sarake", "saraketta", "rinnakkain"]
    static func columns(_ text: String) -> Int? {
        let w = SayState.words(text)
        guard w.contains(where: { columnWords.contains($0) }), let n = w.compactMap({ numbers[$0] }).first, n < 3 else { return nil }
        return n + 1
    }

    static let quoteWords: Set<String> = ["quote", "quotation", "passage", "sitaatti", "lainaus", "kohta"]

    /// "two" / "kaksi" / "2" → 1: which of the numbered boards to open. Nil when a quote is meant.
    static func pick(_ text: String) -> Int? {
        let t = SayEightBit.tokens(text)
        if t.contains(where: { quoteWords.contains($0) }) { return nil }
        return t.last(where: { numbers[$0] != nil }).flatMap { numbers[$0] }
    }

    /// "quote two" / "sitaatti kaksi" → 1: which passage to open whole.
    static func quote(_ text: String) -> Int? {
        let t = SayEightBit.tokens(text)
        guard t.contains(where: { quoteWords.contains($0) }) else { return nil }
        return t.last(where: { numbers[$0] != nil }).flatMap { numbers[$0] }
    }

    /// The words of a piece of text that can find related things: four letters or more, each once.
    static func keywords(_ text: String) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for w in SayState.words(text) where w.count >= 4 && !common.contains(w) && seen.insert(w).inserted { out.append(w) }
        return Array(out.prefix(40))
    }
}

/// Programmes: a saved running order. Each line of the file is something you could say
/// ("earth", "boards zirbes gravity", "8 bit keelynet", "draw a fox", "red star"); "next" and
/// "back" walk through the lines. The files are read and written by the Mac (SayTVProgramme.swift).
enum SayProgramme {
    enum Ask: Equatable { case open(String), add(String) }
    enum Turn { case next, back, first, last }

    static let openWords: Set<String> = ["programme", "program", "programmes", "ohjelma", "ohjelman", "ohjelmaan", "ohjelmaa"]
    static let addWords: Set<String> = ["add", "save", "remember", "put", "lisää", "tallenna", "muista", "pane"]
    static let fillers: Set<String> = SayDeck.fillers.union(["called", "named", "as", "to", "this", "that", "it", "in", "into", "run", "start", "play",
                                                             "nimeltä", "nimellä", "tämä", "tuo", "se", "aloita", "käynnistä"])

    /// "programme demo" opens it; "add this to programme demo" puts what is on screen at its end.
    static func ask(_ text: String) -> Ask? {
        let w = SayState.words(text)
        guard let i = w.lastIndex(where: { openWords.contains($0) }) else { return nil }
        let name = w[(i + 1)...].filter { !fillers.contains($0) }.joined(separator: " ")
        guard !name.isEmpty else { return nil }
        return w[..<i].contains { addWords.contains($0) } ? .add(name) : .open(name)
    }

    /// The steps in a programme file: its lines, without blank ones and "#" comments.
    static func steps(_ file: String) -> [String] {
        file.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    /// "next" / "back" / "first" / "last" in a sentence that asks for nothing else.
    static func turn(_ text: String) -> Turn? {
        guard ask(text) == nil, SayZoom.ask(text) == nil, SayEightBit.ask(text) == nil, SayDeck.query(text) == nil, !SayState.wantsMore(text) else { return nil }
        for w in SayState.words(text).reversed() {
            if SayStory.nextWords.contains(w) { return .next }
            if SayStory.backWords.contains(w) { return .back }
            if SayDeck.firstWords.contains(w) { return .first }
            if SayDeck.lastWords.contains(w) { return .last }
        }
        return nil
    }

    /// Where a turn lands. Nil = not the programme's to take: the deck on screen still has pages that way.
    static func target(_ turn: Turn, at: Int, count: Int, state: SayState) -> Int? {
        let inDeck = state.deck != nil
        switch turn {
        case .next: return inDeck && state.slide + 1 < state.slides ? nil : at + 1
        case .back: return inDeck && state.slide > 0 ? nil : at - 1
        case .first: return inDeck && state.slides > 1 ? nil : 0
        case .last: return inDeck && state.slides > 1 ? nil : count - 1
        }
    }
}

/// 8-bit rooms: the pixel pictures that `convey 8bit` makes (<name>.8bit.png beside its source).
/// "8 bit tesla" shows the ones that fit; "make an 8 bit of rain" has convey draw a new one.
/// The files are found, and convey is run, by the Mac (SayTVDecks.swift).
enum SayEightBit {
    struct Ask: Equatable { let name: String; let make: Bool }

    static let eights: Set<String> = ["8", "eight", "kahdeksan", "kasi"]
    static let bits: Set<String> = ["bit", "bits", "bitti", "bittiä", "bittinen", "bittiset", "bittistä", "bitin"]
    static let joined: Set<String> = ["8bit", "8bits", "eightbit", "8bittinen", "kahdeksanbittinen"]
    static let makeWords: Set<String> = ["make", "new", "create", "generate", "draw", "paint", "tee", "uusi", "luo", "piirrä"]
    static let fillers: Set<String> = SayDeck.fillers.union(["room", "rooms", "picture", "pictures", "pixel", "art", "with", "in",
                                                             "huone", "huoneet", "kuva", "kuvat"])

    /// Words with their digits kept ("8-bit" → "8", "bit"); SayState.words drops the 8.
    static func tokens(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    /// Nil unless "8 bit" / "eight bit" / "8bit" / "kahdeksan bittinen" is said. The name is what
    /// follows it ("8 bit tesla"), else what came before ("tesla in 8 bit"); it may be empty (show all).
    static func ask(_ text: String) -> Ask? {
        let t = tokens(text)
        var from: Int? = nil, to = 0
        for i in t.indices {
            if joined.contains(t[i]) { from = i; to = i + 1 }
            else if eights.contains(t[i]), i + 1 < t.count, bits.contains(t[i + 1]) { from = i; to = i + 2 }
        }
        guard let from else { return nil }
        let before = t[..<from], after = t[to...]
        let make = before.contains { makeWords.contains($0) }
        var name = Array(after.drop { fillers.contains($0) })    // "of rain falling on earth" keeps its "on"
        if name.isEmpty { name = before.filter { !fillers.contains($0) && !makeWords.contains($0) } }
        return Ask(name: name.joined(separator: " "), make: make)
    }

    /// A file name for a new room: "Tesla's coil!" → "tesla-s-coil".
    static func slug(_ name: String) -> String {
        let s = tokens(name).joined(separator: "-")
        return s.isEmpty ? "room" : String(s.prefix(60))
    }
}

struct SayState: Equatable {
    /// The deck on screen (its folder name), or nil; which of its pictures, and how many it has.
    var deck: String? = nil
    var slide = 0
    var slides = 0
    /// The scene of the story on screen, or nil when the canvas shows a shape, flag or picture.
    var scene: Int? = nil
    /// Counts the stirs asked for in the last scene, so that saying "swirl" again stirs again.
    var stirs = 0
    var shape: SayShape? = nil
    /// A flag emoji shown instead of a shape, or nil.
    var flag: String? = nil
    /// The prompt of a generated picture shown instead of a shape, or nil.
    var picture: String? = nil
    var color: SayColor = .white
    /// A second colour: "sininen ja punainen kolmio" is half blue, half red.
    var color2: SayColor? = nil
    /// The last text that changed something (shown small on screen).
    var heard: String = ""

    // ("off" and "pois" are not here: they turn up in ordinary talk and wiped the screen)
    static let clearWords: Set<String> = ["clear", "nothing", "blank", "empty", "tyhjä", "tyhjennä", "tyhjää"]

    /// Apply spoken text. The LAST shape, colour or clear word wins, so a growing
    /// partial transcript ("circle" → "circle no square") lands on the newest word.
    /// Returns true when the picture changed.
    @discardableResult
    mutating func apply(_ text: String) -> Bool {
        if SayDeck.query(text) != nil { return false }   // "boards tesla radio" names a deck; "radio" is not the story here
        if SayProgramme.ask(text) != nil { return false } // "programme rain day" names a programme
        if SayZoom.ask(text) != nil { return false }      // "zoom into rain" asks about rain, it is not the rain scene
        if SayEightBit.ask(text) != nil { return false } // "8 bit rain" names a pixel room, not the rain scene
        let words = SayState.words(text)
        var next = self
        var understood = false
        var lastColorAt = -9                       // where in the sentence the last colour word was
        let asksForPicture = SayState.wantsMore(text)   // "draw a cloud" is a picture, not the cloud scene
        for (i, w) in words.enumerated() {
            if !asksForPicture, let s = SayStory.scene(for: w, inside: next.scene != nil) {
                next.scene = s
                next.shape = nil; next.flag = nil; next.picture = nil
                understood = true; continue
            }
            // "sinipunainen": two colours in one word
            if w.hasPrefix("sinipunai") || w.hasPrefix("punasini") {
                next.color = w.hasPrefix("sini") ? .blue : .red
                next.color2 = w.hasPrefix("sini") ? .red : .blue
                lastColorAt = i; understood = true; continue
            }
            if let s = SayShape.named(w) { next.shape = s; next.flag = nil; next.picture = nil; next.scene = nil; understood = true }
            else if let f = SayFlag.words[w] { next.flag = f; next.shape = nil; next.picture = nil; next.scene = nil; understood = true }
            else if let c = SayColor.named(w) {
                // "blue and red", "sininen ja punainen": the second colour joins the first
                let joined = i >= 2 && lastColorAt == i - 2 && SayState.joiners.contains(words[i - 1])
                if joined, c != next.color { next.color2 = c } else { next.color = c; next.color2 = nil }
                lastColorAt = i
                understood = true
            }
            else if SayState.clearWords.contains(w) { next.shape = nil; next.flag = nil; next.picture = nil; next.scene = nil; understood = true }
        }
        guard understood else { return false }
        if next.shape != nil || next.flag != nil || next.scene != nil || words.contains(where: { SayState.clearWords.contains($0) }) { next.deck = nil }
        next.heard = words.joined(separator: " ")
        let changed = next.shape != shape || next.color != color || next.color2 != color2 || next.flag != flag || next.picture != picture
            || next.scene != scene || next.deck != deck
        self = next
        return changed
    }

    static let joiners: Set<String> = ["ja", "and", "plus", "sekä", "with"]

    static func words(_ text: String) -> [String] {
        text.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    }

    /// Only the words that mean something, in order. Two recognisers (English + Finnish)
    /// listen at once and each keeps re-sending its whole growing transcript; a listener
    /// applies a transcript only when THIS list changed, so one language's old words
    /// cannot overwrite what the other language just heard.
    static func understood(_ text: String) -> [String] {
        words(text).filter { SayShape.named($0) != nil || SayColor.named($0) != nil || SayFlag.words[$0] != nil || clearWords.contains($0)
            || SayStory.scene(for: $0, inside: false) != nil }
    }

    var isEmpty: Bool { shape == nil && flag == nil && picture == nil && scene == nil && deck == nil }

    /// Once per finished sentence (never on a growing partial transcript, which is applied again
    /// and again): "next" / "back" move one scene, and a swirl word in the last scene stirs the
    /// glass. True when it did something.
    @discardableResult
    mutating func applyOnce(_ text: String) -> Bool {
        guard !SayState.wantsMore(text), SayEightBit.ask(text) == nil, SayDeck.query(text) == nil, SayProgramme.ask(text) == nil, SayZoom.ask(text) == nil else { return false }
        let w = SayState.words(text)
        if deck != nil {                       // turning the pages of a deck
            let turn = w.last { SayStory.nextWords.contains($0) || SayStory.backWords.contains($0) || SayDeck.firstWords.contains($0) || SayDeck.lastWords.contains($0) }
            guard let turn else { return false }
            let to = SayStory.nextWords.contains(turn) ? slide + 1 : SayStory.backWords.contains(turn) ? slide - 1 : SayDeck.firstWords.contains(turn) ? 0 : slides - 1
            slide = max(0, min(max(0, slides - 1), to))
            return true
        }
        guard let now = scene else { return false }
        var did = false
        if let last = w.last(where: { SayStory.nextWords.contains($0) || SayStory.backWords.contains($0) }) {
            scene = SayStory.nextWords.contains(last) ? min(SayStory.sceneCount - 1, now + 1) : max(0, now - 1)
            heard = last
            did = true
        }
        if scene == SayStory.sceneCount - 1, w.contains(where: { SayStory.scene(for: $0, inside: true) == SayStory.sceneCount - 1 }) {
            stirs += 1
            did = true
        }
        return did
    }

    // "draw a fox in the snow" / "piirrä kettu lumessa" → a picture to generate.
    static let drawWords: Set<String> = ["draw", "paint", "imagine", "generate", "sketch",
                                         "piirrä", "maalaa", "kuvittele", "generoi", "näytä"]
    static let fillers: Set<String> = ["a", "an", "the", "me", "us", "of", "please", "picture", "image", "photo",
                                       "some", "minulle", "meille", "kuva", "kuvan", "kuvaa"]

    /// The thing to draw, if the text asks for a picture that is not one of the built-in
    /// shapes or flags ("draw a red circle" is a shape, not a picture). Nil otherwise.
    /// The picture generator reads English. Finnish picture words, by stem, so that endings
    /// ("lumessa", "ketun", "metsässä") still match. Longest stem wins.
    static let finnishPictureStems: [(String, String)] = [
        ("kettu", "fox"), ("ketu", "fox"), ("kissa", "cat"), ("koira", "dog"), ("hevo", "horse"), ("lehmä", "cow"),
        ("lammas", "sheep"), ("lampa", "sheep"), ("possu", "pig"), ("sika", "pig"), ("karhu", "bear"), ("susi", "wolf"),
        ("sude", "wolf"), ("hirvi", "moose"), ("hirve", "moose"), ("poro", "reindeer"), ("jänis", "hare"), ("pupu", "bunny"),
        ("orava", "squirrel"), ("siili", "hedgehog"), ("hiiri", "mouse"), ("lintu", "bird"), ("linnu", "bird"),
        ("pöllö", "owl"), ("joutsen", "swan"), ("kotka", "eagle"), ("kala", "fish"), ("hylje", "seal"), ("hylkee", "seal"),
        ("valas", "whale"), ("valaa", "whale"), ("delfiini", "dolphin"), ("leijona", "lion"), ("tiikeri", "tiger"),
        ("norsu", "elephant"), ("apina", "monkey"), ("kirahvi", "giraffe"), ("pingviini", "penguin"), ("käärme", "snake"),
        ("sammakko", "frog"), ("sammako", "frog"), ("perhonen", "butterfly"), ("perhos", "butterfly"), ("mehiläi", "bee"),
        ("lohikäärme", "dragon"), ("yksisarvi", "unicorn"), ("dinosaur", "dinosaur"), ("robot", "robot"),
        ("lumi", "snow"), ("lume", "snow"), ("lunta", "snow"), ("lumiuk", "snowman"), ("jää", "ice"), ("jäällä", "ice"), ("sade", "rain"),
        ("satee", "rain"), ("aurinko", "sun"), ("auringo", "sun"), ("kuu", "moon"), ("kuun", "moon"), ("kuussa", "moon"), ("tähti", "star"), ("tähde", "star"),
        ("pilvi", "cloud"), ("pilve", "cloud"), ("taivas", "sky"), ("taivaa", "sky"), ("sateenkaar", "rainbow"),
        ("revontul", "northern lights"), ("metsä", "forest"), ("puu", "tree"), ("puun", "tree"), ("puussa", "tree"), ("puita", "trees"), ("kuusi", "spruce tree"), ("kuuse", "spruce tree"),
        ("koivu", "birch tree"), ("kukka", "flower"), ("kuka", "flower"), ("ruusu", "rose"), ("sieni", "mushroom"),
        ("siene", "mushroom"), ("marja", "berry"), ("mustik", "blueberry"), ("mansik", "strawberry"), ("omena", "apple"),
        ("järvi", "lake"), ("järve", "lake"), ("meri", "sea"), ("mere", "sea"), ("joki", "river"), ("joe", "river"), ("joessa", "river"),
        ("ranta", "beach"), ("ranna", "beach"), ("saari", "island"), ("saare", "island"), ("vuori", "mountain"),
        ("vuore", "mountain"), ("tunturi", "fell"), ("pelto", "field"), ("pello", "field"), ("niitty", "meadow"),
        ("talo", "house"), ("mökki", "cabin"), ("möki", "cabin"), ("sauna", "sauna"), ("linna", "castle"),
        ("majakka", "lighthouse"), ("majaka", "lighthouse"), ("kirkko", "church"), ("kirko", "church"), ("silta", "bridge"),
        ("silla", "bridge"), ("kaupunki", "city"), ("kaupungi", "city"), ("kylä", "village"), ("tie", "road"), ("tiellä", "road"),
        ("auto", "car"), ("juna", "train"), ("laiva", "ship"), ("vene", "boat"), ("lentokone", "airplane"),
        ("raketti", "rocket"), ("raketi", "rocket"), ("polkupyörä", "bicycle"), ("pyörä", "bicycle"), ("traktori", "tractor"),
        ("avaruu", "space"), ("planeet", "planet"), ("tietokone", "computer"), ("kirja", "book"), ("kitara", "guitar"),
        ("piano", "piano"), ("pallo", "ball"), ("kakku", "cake"), ("kaku", "cake"), ("kahvi", "coffee"), ("jäätelö", "ice cream"),
        ("pulla", "cinnamon bun"), ("lapsi", "child"), ("lapse", "child"), ("tyttö", "girl"), ("tytö", "girl"),
        ("poika", "boy"), ("poja", "boy"), ("nainen", "woman"), ("mies", "man"), ("ukko", "old man"), ("mummo", "grandmother"),
        ("noita", "witch"), ("velho", "wizard"), ("ritari", "knight"), ("prinsess", "princess"), ("merirosvo", "pirate"),
        ("joulupuk", "Santa Claus"), ("tonttu", "elf"), ("tontu", "elf"), ("kummitu", "ghost"),
        ("iso", "big"), ("ison", "big"), ("suuri", "big"), ("suure", "big"), ("pieni", "small"), ("piene", "small"), ("vanha", "old"),
        ("uusi", "new"), ("iloi", "happy"), ("surulli", "sad"), ("kaunis", "beautiful"), ("kaunii", "beautiful"),
        ("hauska", "funny"), ("talvi", "winter"), ("talve", "winter"), ("kesä", "summer"), ("syksy", "autumn"),
        ("kevä", "spring"), ("yö", "night"), ("yöllä", "night"), ("ilta", "evening"), ("illa", "evening"), ("aamu", "morning"),
        ("auringonlasku", "sunset"), ("musta", "black"), ("ruskea", "brown"), ("harmaa", "grey"),
        ("kultai", "golden"), ("lentä", "flying"), ("juokse", "running"), ("ui", "swimming"), ("uiva", "swimming"), ("nukku", "sleeping"),
        ("tanssi", "dancing"), ("laula", "singing"), ("ja", "and"), ("kanssa", "with"),
        ("suomen", "Finnish"), ("suomi", "Finland"), ("suome", "Finland"), ("ruotsi", "Sweden"), ("norja", "Norway"),
        ("lippu", "flag"), ("lipu", "flag"), ("kartta", "map"), ("karta", "map"), ("helsinki", "Helsinki"), ("helsingi", "Helsinki"),
        ("lappi", "Lapland"), ("lapi", "Lapland"),
    ]

    /// Words and "piirrä" mishearings SayTV has learned since it was built (SayTVLearning.swift fills these).
    nonisolated(unsafe) static var learnedWords: [String: String] = [:]
    nonisolated(unsafe) static var learnedDrawWords: Set<String> = []

    /// A picture prompt in English: Finnish words it knows are swapped, the rest are kept and
    /// listed in `unknown` (for a Finnish sentence those are the words it still has to learn).
    static func englishPrompt(_ prompt: String) -> (text: String, changed: Bool, unknown: [String]) {
        var changed = false
        var unknown: [String] = []
        let out = words(prompt).map { w -> String in
            if let l = learnedWords[w] { changed = true; return l }
            if SayColor(rawValue: w) != nil || englishShapeWords.contains(w) { return w }
            if let c = SayColor.named(w) { changed = true; return c.rawValue }
            if let s = SayShape.named(w) { changed = true; return s.rawValue }
            let hit = finnishPictureStems
                .filter { w == $0.0 || ($0.0.count >= 4 && w.hasPrefix($0.0) && w.count <= $0.0.count + 6) }
                .max { $0.0.count < $1.0.count }
            if let hit { changed = true; return hit.1 }
            unknown.append(w)
            return w
        }
        return (out.joined(separator: " "), changed, unknown)
    }

    private static let englishShapeWords: Set<String> = ["circle", "circles", "round", "ball", "dot", "square", "squares", "box",
        "triangle", "triangles", "star", "stars", "heart", "hearts", "love", "diamond", "diamonds", "hexagon", "hexagons",
        "rectangle", "rectangles", "oval", "ellipse", "pentagon", "cross", "plus"]

    /// How the recogniser sometimes writes "piirrä" — counted only as the first word.
    static let drawMishearings: Set<String> = ["piira", "piirä", "piirra", "kiira", "piiri", "piirrän", "piirtää", "piirretään"]

    private static func drawIndex(_ w: [String]) -> Int? {
        if let i = w.lastIndex(where: { drawWords.contains($0) }) { return i }
        if let first = w.first, drawMishearings.contains(first) || learnedDrawWords.contains(first) { return 0 }
        return nil
    }

    /// True while a sentence asking for a picture may still be going on ("draw a …"):
    /// the listener then waits longer before it decides the sentence has ended.
    static func wantsMore(_ text: String) -> Bool { drawIndex(words(text)) != nil }

    /// Typed text says what it wants more plainly than speech: words that are not a shape,
    /// colour, flag or "clear" are a picture to draw, with or without "draw" in front.
    static func typedPicture(_ text: String) -> String? {
        if let asked = imagePrompt(text) { return asked }
        let w = words(text).filter { !fillers.contains($0) && !joiners.contains($0) }
        guard !w.isEmpty, languageSwitch(text) == nil else { return nil }
        if w.allSatisfy({ !understood($0).isEmpty }) { return nil }
        if drawIndex(words(text)) != nil { return nil }
        return words(text).joined(separator: " ")
    }

    static func imagePrompt(_ text: String) -> String? {
        let w = words(text)
        guard let i = drawIndex(w) else { return nil }
        var rest = Array(w[(i + 1)...])
        while let first = rest.first, fillers.contains(first) { rest.removeFirst() }
        let meaningful = rest.filter { !fillers.contains($0) }
        guard !meaningful.isEmpty else { return nil }
        // ("draw a red circle" is a shape; "draw a cloud" is a picture, not the story's cloud scene)
        if meaningful.allSatisfy({ SayShape.named($0) != nil || SayColor.named($0) != nil || SayFlag.words[$0] != nil || clearWords.contains($0) }) { return nil }
        return rest.joined(separator: " ")
    }

    /// Every word SayTV knows, to bias the speech recogniser towards them.
    static var vocabulary: [String] {
        Array(SayShape.synonyms.keys) + Array(SayColor.words.keys) + Array(SayFlag.words.keys)
            + Array(clearWords) + Array(drawWords) + Array(SayStory.words.keys)
    }

    /// "finnish" / "suomi" → "fi"; "english" / "englanti" → "en". The last one said wins.
    static func languageSwitch(_ text: String) -> String? {
        let map = ["finnish": "fi", "finish": "fi", "suomi": "fi",   // the English ear writes "Finnish" as "finish"
                   "suomeksi": "fi", "suomea": "fi",
                   "english": "en", "englanti": "en", "englanniksi": "en", "englantia": "en"]
        return words(text).compactMap { map[$0] }.last
    }

    /// This picture as a /set request path, for copying it to another SayTV.
    var setPath: String {
        var c = URLComponents()
        c.path = "/set"
        c.queryItems = [URLQueryItem(name: "shape", value: shape?.rawValue ?? ""),
                        URLQueryItem(name: "color", value: color.rawValue),
                        URLQueryItem(name: "color2", value: color2?.rawValue ?? ""),
                        URLQueryItem(name: "flag", value: flag ?? ""),
                        URLQueryItem(name: "picture", value: picture ?? ""),
                        URLQueryItem(name: "heard", value: heard)]
        return c.string ?? "/set"
    }

    var json: String {
        let s = shape.map { "\"\($0.rawValue)\"" } ?? "null"
        let h = heard.replacingOccurrences(of: "\"", with: "")
        let f = flag.map { "\"\($0)\"" } ?? "null"
        let p = picture.map { "\"\($0.replacingOccurrences(of: "\"", with: ""))\"" } ?? "null"
        return "{\"deck\":\(deck.map { "\"\($0.replacingOccurrences(of: "\"", with: ""))\"" } ?? "null"),\"slide\":\(slide),\"slides\":\(slides),\"scene\":\(scene.map(String.init) ?? "null"),\"shape\":\(s),\"color\":\"\(color.rawValue)\",\"color2\":\(color2.map { "\"\($0.rawValue)\"" } ?? "null"),\"flag\":\(f),\"picture\":\(p),\"heard\":\"\(h)\"}"
    }
}

/// The tiny HTTP surface: GET /say?text=red%20circle · GET /state
enum SayHTTP {
    struct Request: Equatable { var path: String; var query: [String: String] }

    static func parse(_ raw: String) -> Request? {
        guard let line = raw.components(separatedBy: "\r\n").first ?? raw.components(separatedBy: "\n").first
        else { return nil }
        let parts = line.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET" || parts[0] == "POST" else { return nil }
        let target = String(parts[1])
        let pq = target.split(separator: "?", maxSplits: 1).map(String.init)
        var query: [String: String] = [:]
        if pq.count == 2 {
            for pair in pq[1].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
                let v = (kv.count == 2 ? kv[1] : "").replacingOccurrences(of: "+", with: " ")
                query[kv[0]] = v.removingPercentEncoding ?? v
            }
        }
        return Request(path: pq.first ?? "/", query: query)
    }

    static func response(_ body: String, status: String = "200 OK") -> String {
        "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(body.utf8.count)\r\nConnection: close\r\n\r\n\(body)"
    }

    /// Route a request against the state. Returns (response, picture changed).
    static func handle(_ raw: String, state: inout SayState) -> (String, Bool) {
        guard let req = parse(raw) else { return (response("{\"error\":\"bad request\"}", status: "400 Bad Request"), false) }
        switch req.path {
        case "/say":
            var changed = state.apply(req.query["text"] ?? "")
            if state.applyOnce(req.query["text"] ?? "") { changed = true }
            return (response(state.json), changed)
        case "/set":
            // Exact copy of another SayTV's picture (the Mac app sends this to the TV app).
            var next = state
            next.shape = req.query["shape"].flatMap { SayShape(rawValue: $0) }
            next.color = req.query["color"].flatMap { SayColor(rawValue: $0) } ?? .white
            next.color2 = req.query["color2"].flatMap { SayColor(rawValue: $0) }
            next.flag = req.query["flag"].flatMap { $0.isEmpty ? nil : $0 }
            next.picture = req.query["picture"].flatMap { $0.isEmpty ? nil : $0 }
            next.heard = req.query["heard"] ?? ""
            let changed = next != state
            state = next
            return (response(state.json), changed)
        case "/state", "/":
            return (response(state.json), false)
        default:
            return (response("{\"error\":\"not found\"}", status: "404 Not Found"), false)
        }
    }
}
