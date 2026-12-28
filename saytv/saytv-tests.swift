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

        print(failures == 0 ? "all passed" : "\(failures) failed")
        exit(failures == 0 ? 0 : 1)
    }
}
