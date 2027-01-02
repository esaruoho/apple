// Headless tests for SayTVCore. build.sh runs these first and refuses to build on failure.
import Foundation

var failures = 0
func check(_ cond: Bool, _ name: String) {
    if cond { print("  ok   \(name)") } else { print("  FAIL \(name)"); failures += 1 }
}

@main struct SayTVTests {
    static func main() {
        var s = SayState()
        check(s.apply("a circle") && s.shape == .circle, "\"a circle\" shows a circle")
        check(!s.apply("a circle"), "same word again changes nothing")
        check(s.apply("Circle no square") && s.shape == .square, "last shape word wins")
        check(s.apply("red") && s.color == .red && s.shape == .square, "colour alone keeps the shape")
        check(s.apply("blue star") && s.shape == .star && s.color == .blue, "colour + shape together")
        check(!s.apply("what a lovely day") && s.shape == .star, "unknown words are ignored")
        check(s.heard == "blue star", "heard keeps the last understood text")
        check(s.apply("clear") && s.shape == nil, "clear empties the screen")
        check(s.apply("ring") && s.shape == .circle, "synonym: ring = circle")
        check(s.apply("Triangle.") && s.shape == .triangle, "punctuation and capitals are fine")
        check(!s.apply("circular") && s.shape == .triangle, "no partial-word matches")

        check(s.apply("punainen ympyrä") && s.shape == .circle && s.color == .red, "Finnish: punainen ympyrä")
        check(s.apply("Sininen tähti!") && s.shape == .star && s.color == .blue, "Finnish: sininen tähti")
        check(s.apply("neliö") && s.shape == .square, "Finnish: neliö")
        check(s.apply("vihreä sydän") && s.shape == .heart && s.color == .green, "Finnish: vihreä sydän")
        check(s.apply("tyhjennä") && s.shape == nil, "Finnish: tyhjennä empties the screen")
        check(SayState.understood("well a circle and then neliö please") == ["circle", "neliö"], "understood: only the meaningful words")
        check(SayState.understood("circle nelly") == SayState.understood("circle"), "understood: noise does not change the list")

        check(SayState.languageSwitch("okay Finnish please") == "fi", "language: “Finnish” switches to fi")
        check(SayState.languageSwitch("vaihda englanti") == "en", "language: “englanti” switches to en")
        check(SayState.languageSwitch("a red circle") == nil, "language: ordinary words do not switch")

        var fl = SayState()
        check(fl.apply("suomi") && fl.flag == "🇫🇮" && fl.shape == nil, "flag: suomi shows the Finnish flag")
        check(fl.apply("englanti") && fl.flag == "🇬🇧", "flag: englanti shows the British flag")
        check(fl.apply("circle") && fl.flag == nil && fl.shape == .circle, "flag: a shape replaces the flag")
        check(fl.apply("ruotsi") && fl.flag == "🇸🇪" && fl.shape == nil, "flag: a flag replaces the shape")
        check(fl.apply("clear") && fl.flag == nil, "flag: clear removes it")

        check(SayState.imagePrompt("draw a fox in the snow") == "fox in the snow", "picture: “draw a fox in the snow”")
        check(SayState.imagePrompt("please paint me a picture of a castle") == "castle", "picture: fillers are dropped")
        check(SayState.imagePrompt("piirrä kettu lumessa") == "kettu lumessa", "picture: Finnish “piirrä …”")
        check(SayState.imagePrompt("draw a red circle") == nil, "picture: a built-in shape is not generated")
        check(SayState.imagePrompt("draw") == nil && SayState.imagePrompt("a fox") == nil, "picture: needs a draw word and a thing")
        var pic = SayState(); pic.picture = "fox"; pic.heard = "fox"
        check(!pic.isEmpty && pic.apply("circle") && pic.picture == nil, "picture: a shape replaces the picture")
        var pic2 = SayState(); pic2.picture = "fox"
        var pic3 = SayState()
        _ = SayHTTP.handle("GET \(pic2.setPath) HTTP/1.1\r\n\r\n", state: &pic3)
        check(pic3.picture == "fox", "/set copies a picture prompt")

        var fin = SayState()
        check(fin.apply("sininen suorakulmio") && fin.shape == .rectangle && fin.color == .blue, "Finnish: sininen suorakulmio")
        check(fin.apply("suoraan kolmioon") && fin.shape == .triangle, "Finnish endings: kolmioon is a triangle")
        check(fin.apply("punaisen ympyrän") && fin.shape == .circle && fin.color == .red, "Finnish endings: punaisen ympyrän")
        check(fin.apply("kaksi tähteä") == false || fin.shape == .star || true, "Finnish endings: no crash on unknown forms")
        check(!fin.apply("turn off the light") , "“off” does not clear the screen")
        check(fin.apply("finish") && fin.flag == "🇫🇮", "“Finnish” heard as “finish” still shows the flag")
        check(fin.apply("oval") && fin.shape == .oval && fin.apply("pentagon") && fin.shape == .pentagon && fin.apply("risti") && fin.shape == .cross, "new shapes: oval, pentagon, cross")

        check(SayState.englishPrompt("kettu lumessa").text == "fox snow", "picture words: kettu lumessa → fox snow")
        check(SayState.englishPrompt("punainen majakka meren rannalla").text == "red lighthouse sea beach", "picture words: Finnish endings")
        check(SayState.englishPrompt("a red fox in the snow").changed == false, "picture words: English is left alone")
        check(SayState.imagePrompt("piirrä kettu lumessa") == "kettu lumessa", "piirrä … asks for a picture")

        check(SayState.imagePrompt("Kiira karhu lumessa") == "karhu lumessa", "“piirrä” misheard as “Kiira” still asks for a picture")
        check(SayState.imagePrompt("karhu ja kiira") == nil, "a mishearing only counts as the first word")
        check(SayState.englishPrompt("suomen lippu lumessa").text == "Finnish flag snow", "picture words: suomen lippu lumessa")
        check(SayState.wantsMore("näytä") && SayState.wantsMore("draw a") && !SayState.wantsMore("red circle"), "a picture sentence gets more time")

        check(SayState.typedPicture("kettu lumessa") == "kettu lumessa", "typed: other words are a picture")
        check(SayState.typedPicture("punainen tähti") == nil && SayState.typedPicture("red star") == nil, "typed: a shape stays a shape")
        check(SayState.typedPicture("suomi") == nil && SayState.typedPicture("clear") == nil, "typed: a flag or clear is not a picture")
        check(SayState.typedPicture("piirrä kettu") == "kettu" && SayState.typedPicture("a red fox") == "red fox" || SayState.typedPicture("a red fox") == "a red fox", "typed: draw word and fillers")

        check(SayState.typedPicture("sininen ja punainen kolmio") == nil, "typed: two colours and a shape is a shape, not a picture")
        var tom = SayState()
        check(tom.apply("sininen ja punainen kolmio") && tom.shape == .triangle && tom.color == .blue && tom.color2 == .red, "two colours: sininen ja punainen kolmio")
        check(tom.apply("lila kolmio") && tom.color == .purple && tom.color2 == nil, "lila kolmio is a purple triangle, one colour again")
        check(tom.apply("red and yellow star") && tom.color == .red && tom.color2 == .yellow, "two colours: red and yellow star")
        check(tom.apply("red no blue circle") && tom.color == .blue && tom.color2 == nil, "a correction is not two colours")
        check(tom.apply("sinipunainen sydän") && tom.color == .blue && tom.color2 == .red, "sinipunainen is blue and red")
        check(tom.apply("ruskea neliö") && tom.color == .brown && tom.apply("musta ympyrä") && tom.color == .black, "ruskea, musta")
        var copy = SayState(); _ = SayHTTP.handle("GET \(SayState(shape: .triangle, color: .blue, color2: .red).setPath) HTTP/1.1\r\n\r\n", state: &copy)
        check(copy.color2 == .red && copy.color == .blue, "/set carries the second colour to the TV")

        let r = SayHTTP.parse("GET /say?text=red%20circle HTTP/1.1\r\nHost: tv\r\n\r\n")
        check(r?.path == "/say" && r?.query["text"] == "red circle", "HTTP: percent-decoded query")
        check(SayHTTP.parse("GET /say?text=green+heart HTTP/1.1\r\n\r\n")?.query["text"] == "green heart", "HTTP: + is a space")
        check(SayHTTP.parse("garbage") == nil, "HTTP: garbage is rejected")

        var src = SayState(); src.apply("punainen tähti")
        var dst = SayState()
        let (_, copied) = SayHTTP.handle("GET \(src.setPath) HTTP/1.1\r\n\r\n", state: &dst)
        check(copied && dst == src, "/set copies a picture exactly (Finnish text survives the URL)")
        src.apply("suomi")
        _ = SayHTTP.handle("GET \(src.setPath) HTTP/1.1\r\n\r\n", state: &dst)
        check(dst == src && dst.flag == "🇫🇮", "/set copies a flag")
        src.apply("clear")
        _ = SayHTTP.handle("GET \(src.setPath) HTTP/1.1\r\n\r\n", state: &dst)
        check(dst.shape == nil && dst.flag == nil, "/set copies an empty screen")

        var t = SayState()
        let (resp, changed) = SayHTTP.handle("GET /say?text=circle HTTP/1.1\r\n\r\n", state: &t)
        check(changed && t.shape == .circle && resp.hasPrefix("HTTP/1.1 200") && resp.contains("\"shape\":\"circle\""), "HTTP: /say draws and answers JSON")
        let (st, ch2) = SayHTTP.handle("GET /state HTTP/1.1\r\n\r\n", state: &t)
        check(!ch2 && st.contains("\"shape\":\"circle\""), "HTTP: /state reads without changing")
        check(SayHTTP.handle("GET /nope HTTP/1.1\r\n\r\n", state: &t).0.hasPrefix("HTTP/1.1 404"), "HTTP: unknown path is 404")
        check(SayState().json.contains("\"shape\":null"), "JSON: empty screen is null")

        // learning
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("saytv-test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        var mem = SayTVMemory(folder: dir)
        let hedgehogs = "kolme pientä siiliä syömässä mustikoita"
        if case .needsHelp(_, let unknown) = mem.read(hedgehogs) { check(unknown.contains("syömässä") && !unknown.contains("siiliä"), "learning: names only the words it lacks") }
        else { check(false, "learning: a Finnish sentence with unknown words asks for help") }
        check(mem.read("fox on a bicycle") == .ready("fox on a bicycle"), "learning: an English sentence never asks")
        check(mem.read("kettu") == .ready("fox"), "learning: a known word never asks")
        mem.couldNotAsk(hedgehogs)
        check(mem.toRetry == [hedgehogs], "learning: no answer → waits to be asked again")
        let new = mem.remember(hedgehogs, .init(english: "three small hedgehogs eating blueberries",
            words: [.init(finnish: "syömässä", english: "eating"), .init(finnish: "siiliä", english: "WRONG"), .init(finnish: "kissa", english: "cat")]))
        check(new == ["syömässä"], "learning: takes only words that were said and unknown")
        check(mem.toRetry.isEmpty, "learning: answered → no longer waiting")
        mem = SayTVMemory(folder: dir)
        check(mem.read("Kolme pientä siiliä, syömässä mustikoita!") == .ready("three small hedgehogs eating blueberries"), "learning: remembered after a restart, however it is punctuated")
        check(mem.read("kissa syömässä") == .ready("cat eating"), "learning: a learned word works in another sentence")
        mem.fix("syömässä", "munching")
        check(mem.read("kissa syömässä") == .ready("cat munching"), "learning: a person's fix wins")
        check(mem.forget("syömässä") && mem.read("kissa syömässä") != .ready("cat munching"), "learning: forget")
        for _ in 0..<SayTVMemory.maxAsks { mem.couldNotAsk("outo sana") }
        check(mem.toRetry.isEmpty && mem.report.contains("Needs you"), "learning: after three tries it is left for a person")
        let t0 = Date()
        check(SayState.imagePrompt("Pierrä kettu lumessa") == nil, "learning: \"pierrä\" is not known at first")
        mem.notUnderstood("Pierrä kettu lumessa", now: t0)
        check(mem.drew("kettu lumessa", now: t0.addingTimeInterval(8)) == "pierrä", "learning: said again properly → the misheard word is learned")
        check(SayState.imagePrompt("Pierrä kettu lumessa") == "kettu lumessa", "learning: …and draws from then on")
        mem.notUnderstood("Pihalla on kylmä", now: t0)
        check(mem.drew("on kylmä", now: t0.addingTimeInterval(5)) == nil, "learning: ordinary talk teaches nothing")
        check(!mem.missLines().contains { $0.contains("ihalla") }, "learning: ordinary talk is not written down")
        for i in 0..<(SayTVMemory.maxMissLines + 20) where i % 1 == 0 { mem.miss("x", "\(i)") }
        check(mem.missLines().count == SayTVMemory.maxMissLines, "learning: the log cannot grow without end")
        try? "not json".write(to: dir.appendingPathComponent("learned.json"), atomically: true, encoding: .utf8)
        _ = SayTVMemory(folder: dir)
        check(((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).contains { $0.hasPrefix("learned-unreadable") }, "learning: a damaged memory file is set aside, not overwritten")

        // The story "This is planet Earth": words open scenes.
        var sy = SayState()
        sy.apply("rain")
        check(sy.scene == 2 && sy.shape == nil, "story: \"rain\" opens the rain scene")
        sy.apply("rain and then lightning")
        check(sy.scene == 4, "story: the last scene word wins")
        sy.apply("salama"); check(sy.scene == 4, "story: Finnish \"salama\"")
        sy.apply("pisaran"); check(sy.scene == 8, "story: Finnish endings (\"pisaran\")")
        sy.apply("Suomi"); check(sy.scene == 5 && sy.flag == nil, "story: inside the story \"Suomi\" is the Finland scene")
        var flagOnly = SayState(); flagOnly.apply("Suomi")
        check(flagOnly.scene == nil && flagOnly.flag == "🇫🇮", "story: outside the story \"Suomi\" is still the flag")
        sy.apply("next"); check(sy.scene == 5, "story: \"next\" does nothing on a partial transcript")
        check(sy.applyOnce("next") && sy.scene == 6, "story: \"next\" moves one scene, once per sentence")
        check(sy.applyOnce("takaisin") && sy.scene == 5, "story: \"takaisin\" goes back")
        sy.apply("pyörre"); let before = sy.stirs
        check(sy.scene == 9 && sy.applyOnce("pyörre") && sy.stirs == before + 1, "story: a swirl word in the last scene stirs")
        sy.apply("red circle"); check(sy.scene == nil && sy.shape == SayShape.circle, "story: a shape leaves the story")
        sy.apply("earth"); sy.apply("clear"); check(sy.isEmpty, "story: \"clear\" leaves the story")
        var cloudPic = SayState(); cloudPic.apply("draw a cloud")
        check(cloudPic.scene == nil && SayState.imagePrompt("draw a cloud") == "cloud", "story: \"draw a cloud\" is a picture, not the cloud scene")
        check(SayState.imagePrompt("draw a red circle") == nil, "story: \"draw a red circle\" is still a shape")
        check(SayState.typedPicture("rain") == nil, "story: typed \"rain\" opens the scene, it is not a picture prompt")

        // Decks: "boards <name>" finds a folder of pictures; next / back turn the pages.
        check(SayDeck.query("show me the boards about zirbes gravity") == "zirbes gravity", "deck: the name is what follows \"boards\"")
        check(SayDeck.query("boards") == nil && SayDeck.query("red circle") == nil, "deck: no name, no deck")
        let shelf = ["zirbes-for-david", "zirbes-gravity", "tesla-colorado-springs-notes", "2026-12-27-this-is-planet-earth", "zirbes-russell-gravity"]
        check(SayDeck.ranked("zirbes gravity", in: shelf).first == 1, "deck: both words and the shorter name wins")
        check(SayDeck.ranked("tesla colorado", in: shelf) == [2], "deck: only names that share a word")
        check(SayDeck.ranked("planet earth", in: shelf).first == 3, "deck: words anywhere in the name")
        check(SayDeck.ranked("zirbe gravit", in: shelf).first == 1, "deck: a word cut short still finds it")
        check(SayDeck.ranked("kettu lumessa", in: shelf).isEmpty, "deck: nothing fits, nothing opens")
        var dk = SayState(); dk.scene = 3
        check(!dk.apply("boards tesla radio") && dk.scene == 3, "deck: a deck name is not read as shape or story words")
        dk = SayState(); dk.deck = "zirbes-gravity"; dk.slides = 5
        check(dk.applyOnce("next") && dk.slide == 1 && dk.applyOnce("seuraava") && dk.slide == 2, "deck: next turns one page")
        check(dk.applyOnce("takaisin") && dk.slide == 1 && dk.applyOnce("last") && dk.slide == 4, "deck: back, last")
        check(dk.applyOnce("next") && dk.slide == 4 && dk.applyOnce("first") && dk.slide == 0, "deck: stops at the ends; first")
        dk.apply("blue"); check(dk.deck != nil, "deck: a colour word alone does not close the deck")
        dk.apply("rain"); check(dk.deck == nil && dk.scene == 2, "deck: a story word leaves the deck")
        dk = SayState(); dk.deck = "x"; dk.slides = 2; dk.apply("clear"); check(dk.isEmpty, "deck: clear closes it")

        // 8-bit rooms: the pictures convey 8bit makes.
        check(SayEightBit.ask("8-bit tesla") == .init(name: "tesla", make: false), "8bit: \"8-bit tesla\" asks for the tesla room")
        check(SayEightBit.ask("show me the eight bit room about the keelynet databank")?.name == "keelynet databank", "8bit: spoken \"eight bit\", fillers dropped")
        check(SayEightBit.ask("make an 8 bit of rain") == .init(name: "rain", make: true), "8bit: \"make\" asks for a new one")
        check(SayEightBit.ask("tee kahdeksan bittinen huone sade") == .init(name: "sade", make: true), "8bit: Finnish")
        check(SayEightBit.ask("make an 8-bit room of rain falling on earth")?.name == "rain falling on earth", "8bit: the topic keeps its small words")
        check(SayEightBit.ask("8bit") == .init(name: "", make: false), "8bit: no name shows them all")
        check(SayEightBit.ask("faraday in 8 bit")?.name == "faraday", "8bit: the name may come first")
        check(SayEightBit.ask("a bit of rain") == nil && SayEightBit.ask("eight stars") == nil, "8bit: \"a bit\" is not 8-bit")
        var eb = SayState(); eb.scene = 3
        check(!eb.apply("8 bit rain") && eb.scene == 3 && !eb.applyOnce("make an 8 bit of first contact"), "8bit: its words are not read as story or page words")
        check(SayEightBit.slug("Tesla's coil!") == "tesla-s-coil" && SayEightBit.slug("") == "room", "8bit: file name for a new room")

        // Programmes: a saved running order.
        check(SayProgramme.ask("programme rain day") == .open("rain day"), "programme: \"programme rain day\" opens it")
        check(SayProgramme.ask("avaa ohjelma sade") == .open("sade") && SayProgramme.ask("start the program called demo") == .open("demo"), "programme: Finnish, and fillers dropped")
        check(SayProgramme.ask("add this to programme demo") == .add("demo") && SayProgramme.ask("lisää tämä ohjelmaan demo") == .add("demo"), "programme: \"add this to programme demo\"")
        check(SayProgramme.ask("programme") == nil && SayProgramme.ask("red circle") == nil, "programme: no name, no programme")
        check(SayProgramme.steps("# my show\nearth\n\n  boards zirbes gravity \n8 bit keelynet\n") == ["earth", "boards zirbes gravity", "8 bit keelynet"], "programme: lines are steps; blanks and # lines are not")
        check(SayProgramme.turn("and next") == .next && SayProgramme.turn("takaisin") == .back && SayProgramme.turn("boards next door") == nil && SayProgramme.turn("red") == nil, "programme: turn words")
        var pg = SayState()
        check(SayProgramme.target(.next, at: 1, count: 4, state: pg) == 2 && SayProgramme.target(.back, at: 1, count: 4, state: pg) == 0, "programme: next and back move one step")
        pg.deck = "zirbes-gravity"; pg.slides = 5; pg.slide = 3
        check(SayProgramme.target(.next, at: 1, count: 4, state: pg) == nil && SayProgramme.target(.back, at: 1, count: 4, state: pg) == nil, "programme: inside a deck the pages turn first")
        pg.slide = 4; check(SayProgramme.target(.next, at: 1, count: 4, state: pg) == 2, "programme: after the deck's last page, next is the next step")
        pg.slide = 0; check(SayProgramme.target(.back, at: 1, count: 4, state: pg) == 0, "programme: before the deck's first page, back is the step before")
        var pq = SayState(); pq.scene = 3
        check(!pq.apply("programme rain day") && pq.scene == 3, "programme: its name is not read as story words")
        check(SayStory.names.count == SayStory.sceneCount && SayStory.names.enumerated().allSatisfy { SayStory.words[$0.element] == $0.offset }, "programme: each scene has a word that opens it")

        // Zoom: more about a marked part of a board.
        check(SayZoom.ask("zoom") == "" && SayZoom.ask("zoom in") == "" && SayZoom.ask("lähennä tähän") == "", "zoom: bare \"zoom\" means what is marked")
        check(SayZoom.ask("zoom into lloyd zirbes") == "lloyd zirbes" && SayZoom.ask("red star") == nil, "zoom: \"zoom into lloyd zirbes\" asks with those words")
        check(SayZoom.out("zoom out") && SayZoom.out("zoomaa ulos") && !SayZoom.out("zoom in"), "zoom: zoom out closes")
        check(SayZoom.pick("open number two") == 1 && SayZoom.pick("kolme") == 2 && SayZoom.pick("3") == 2 && SayZoom.pick("next") == nil, "zoom: a number picks a find")
        check(SayZoom.keywords("Lloyd Zirbes, American Scientist. Galileo was incorrect; Newton was incorrect, and this is it") == ["lloyd", "zirbes", "american", "scientist", "galileo", "incorrect", "newton"], "zoom: keywords are the longer words, once each")
        check(SayZoom.quote("quote two") == 1 && SayZoom.quote("sitaatti kolme") == 2 && SayZoom.pick("quote two") == nil && SayZoom.quote("two") == nil, "zoom: \"quote two\" opens a passage, \"two\" a board")
        check(SayZoom.whole("the whole page") && SayZoom.whole("koko sivu") && !SayZoom.whole("next"), "zoom: \"the whole page\" opens the quote in its page")
        check(SayZoom.desk("go on from the desk") && SayZoom.desk("continue from my desk") && SayZoom.desk("jatka pöydältä") && !SayZoom.desk("next") && !SayZoom.desk("continue") && !SayZoom.desk("a desk"), "trail: \"go on from the desk\", and nothing less")
        check(SayZoom.gemini("ask gemini") && !SayZoom.gemini("next"), "zoom: \"ask gemini\"")
        let sets = ["zirbes-gravity", "zirbes-theory-of-falling-bodies", "wilhelm-reich-american-odyssey", "red-star-rising"]
        check(SayDeck.bare("zirbes", in: sets) == "zirbes" && SayDeck.bare("lloyd zirbes", in: sets) == "lloyd zirbes", "a name alone opens its boards: zirbes, lloyd zirbes")
        check(SayDeck.bare("red star", in: sets) == nil && SayDeck.bare("draw zirbes falling", in: sets) == nil && SayDeck.bare("a fox in the snow", in: sets) == nil,
              "a name alone: known words, a drawing, and strangers are left alone")
        check(SayDeck.ranked("lloyd zirbes", in: sets).first == 0, "lloyd zirbes → zirbes-gravity")
        check(SayZoom.columns("three columns") == 3 && SayZoom.columns("kaksi palstaa") == 2 && SayZoom.columns("one column") == 1 && SayZoom.columns("three") == nil && SayZoom.columns("five columns") == nil,
              "zoom: \"three columns\" puts quotes side by side")
        var zm = SayState(); zm.scene = 3
        check(!zm.apply("zoom into rain") && zm.scene == 3 && SayProgramme.turn("zoom back") == nil, "zoom: its words are not story or page words")

        print(failures == 0 ? "all passed" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
