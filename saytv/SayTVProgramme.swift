// SayTVProgramme — a saved running order for SayTV (Mac only): boards, 8-bit rooms, story scenes,
// drawn pictures and shapes, one after the other. "programme demo" starts it; "next" / "back" walk it.
//
// A programme is a text file in ~/Library/Application Support/SayTV/programmes/<name>.txt. Each
// line is something you could say to SayTV. Write it in any editor, or build it by voice: put
// something on the screen and say "add this to programme demo". Which words do what is pure logic:
// SayProgramme in SayTVCore.swift.
//
// FEATURE-CARD >> features/saytv.feature
#if os(macOS)
import Foundation

final class SayTVProgrammes {
    struct Running { let name: String; let steps: [String]; var at: Int }

    static let home = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("SayTV/programmes")

    var running: Running?

    /// The programmes there are, by name.
    var names: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: Self.home.path)) ?? [])
            .filter { $0.hasSuffix(".txt") }.map { String($0.dropLast(4)) }.sorted()
    }

    private static func file(_ name: String) -> URL { home.appendingPathComponent(name + ".txt") }

    /// The programme whose name fits what was said, with its steps. Nil when none fits or it is empty.
    func find(_ said: String) -> Running? {
        let all = names
        let slug = SayEightBit.slug(said)
        guard let name = all.first(where: { $0 == slug }) ?? SayDeck.ranked(said, in: all).first.map({ all[$0] }),
              let text = try? String(contentsOf: Self.file(name), encoding: .utf8) else { return nil }
        let steps = SayProgramme.steps(text)
        return steps.isEmpty ? nil : Running(name: name, steps: steps, at: 0)
    }

    /// Put a line at the end of a programme (made if it is not there). Gives its name and new length.
    func add(_ line: String, to said: String) -> (String, Int)? {
        let all = names
        let slug = SayEightBit.slug(said)
        let name = all.first(where: { $0 == slug }) ?? SayDeck.ranked(said, in: all).first.map({ all[$0] }) ?? slug
        try? FileManager.default.createDirectory(at: Self.home, withIntermediateDirectories: true)
        var text = (try? String(contentsOf: Self.file(name), encoding: .utf8)) ?? ""
        if !text.isEmpty, !text.hasSuffix("\n") { text += "\n" }
        text += line + "\n"
        guard (try? text.write(to: Self.file(name), atomically: true, encoding: .utf8)) != nil else { return nil }
        return (name, SayProgramme.steps(text).count)
    }
}
#endif
