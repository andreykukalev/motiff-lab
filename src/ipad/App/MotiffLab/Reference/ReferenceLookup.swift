import SwiftUI

/// A root a chord or a scale of the Reference starts on (music-core's `KeyReference.Roots`): a letter ("step", 0 for C to 6
/// for B) with its accidental ("alter"), its letter name for symbols and its name in the note naming asked for.
struct ReferenceRoot: Equatable, Identifiable {
    var step: Int
    var alter: Int
    var letter: String
    var name: String
    var id: String { "\(step).\(alter)" }

    init(step: Int, alter: Int, letter: String = "", name: String = "") {
        self.step = step
        self.alter = alter
        self.letter = letter
        self.name = name
    }

    init?(_ value: Any?) {
        guard let root = value as? [String: Any], let step = root["step"] as? Int, let alter = root["alter"] as? Int else { return nil }
        self.init(step: step, alter: alter, letter: root["letter"] as? String ?? "", name: root["name"] as? String ?? "")
    }

    static func == (left: ReferenceRoot, right: ReferenceRoot) -> Bool {
        left.step == right.step && left.alter == right.alter
    }
}

/// Chords or Scales of the Reference as music-core answers them (`reference.chord`, `reference.scale` on piece 0): the
/// seventeen roots, what can be built on them, and the card of the one chosen. The app only lays them out.
struct ReferenceLookup {
    /// A chord or a scale to choose: its id ("minor7", "dorian"), for a chord the symbol after the root, and its name; the
    /// group it is offered in ("Triad", "Mode", …) and a scale's name within it ("major" of the pentatonics), since v0.5.
    struct Choice: Identifiable, Equatable {
        var id: String
        var suffix: String
        var name: String
        var family = ""
        var short = ""
    }

    /// A chord's own card (`ChordCard`): symbol, name, degrees over notes, then root position and each inversion.
    struct Chord: Equatable {
        struct Position: Equatable, Identifiable {
            var inversion: Int
            var title: String
            /// "6", "6/4", "6/5", "4/3", "2" for a triad or a seventh turned; nil otherwise.
            var figure: String?
            var notes: [String]
            var block: ReferenceCard.Sound
            var arpeggio: ReferenceCard.Sound
            var id: Int { inversion }
        }

        var root: ReferenceRoot
        var type: String
        var symbol: String
        var name: String
        var formula: [String]
        var notes: [String]
        var positions: [Position]
    }

    /// A scale's own card (`ScaleCard`): its name, degrees over notes, the way down when it differs, and its sound up and down.
    struct Scale: Equatable {
        var root: ReferenceRoot
        var form: String
        var name: String
        var formula: [String]
        var notes: [String]
        var descending: [String]
        var sound: ReferenceCard.Sound
    }

    var roots: [ReferenceRoot]
    /// The chords of `reference.chord` ("types") or the scales of `reference.scale` ("forms").
    var choices: [Choice]
    var chord: Chord?
    var scale: Scale?

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        roots = (object["roots"] as? [Any] ?? []).compactMap { ReferenceRoot($0) }
        choices = ((object["types"] ?? object["forms"]) as? [[String: Any]] ?? []).compactMap { choice in
            guard let id = choice["id"] as? String else { return nil }
            let name = choice["name"] as? String ?? ""
            return Choice(id: id, suffix: choice["suffix"] as? String ?? "", name: name, family: choice["family"] as? String ?? "",
                          short: choice["short"] as? String ?? name)
        }
        guard let card = object["card"] as? [String: Any], let root = ReferenceRoot(card["root"]) else { return }
        let formula = card["formula"] as? [String] ?? []
        let notes = card["notes"] as? [String] ?? []
        if let type = card["type"] as? String {
            let positions = (card["positions"] as? [[String: Any]] ?? []).compactMap(Self.position)
            chord = Chord(root: root, type: type, symbol: card["symbol"] as? String ?? "", name: card["name"] as? String ?? "",
                          formula: formula, notes: notes, positions: positions)
        } else if let form = card["form"] as? String, let raw = card["sound"] as? [String: Any],
                  let sound = ReferenceCard.sound(raw, title: card["name"] as? String, notes: notes) {
            scale = Scale(root: root, form: form, name: card["name"] as? String ?? "", formula: formula, notes: notes,
                          descending: card["descending"] as? [String] ?? [], sound: sound)
        }
    }

    private static func position(_ item: [String: Any]) -> Chord.Position? {
        let notes = item["notes"] as? [String] ?? []
        guard let inversion = item["inversion"] as? Int,
              let block = (item["block"] as? [String: Any]).flatMap({ ReferenceCard.sound($0, title: item["title"] as? String, notes: notes) }),
              let arpeggio = (item["arpeggio"] as? [String: Any]).flatMap({ ReferenceCard.sound($0, title: item["title"] as? String, notes: notes) })
        else { return nil }
        return Chord.Position(inversion: inversion, title: item["title"] as? String ?? "", figure: item["figure"] as? String,
                              notes: notes, block: block, arpeggio: arpeggio)
    }
}
