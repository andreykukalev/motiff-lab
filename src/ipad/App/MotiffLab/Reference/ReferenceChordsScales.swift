import SwiftUI

/// «Аккорды и гаммы» (v0.5, the web's ChordsScalesChoice): a chord or a scale from a root, chosen apart from how it sounds,
/// the position, the spacing and the way a chord is played, or the way and the octaves of a scale. Kept while the sheet is
/// open; nothing of it is saved.
struct SoundingChoice: Equatable {
    var scale = false
    var inversion = 0
    /// "close" or "open".
    var spacing = "close"
    /// A chord's way: "together", "up", "down", "upAndDown", "broken".
    var pattern = "upAndDown"
    /// A scale's way: "up", "down", "upAndDown".
    var scalePattern = "upAndDown"
    var octaves = 1
    var loop = false

    /// The `reference.sounding` request for the chord or the scale chosen.
    func request(root: ReferenceRoot, type: String?, form: String?, language: String, naming: String) -> [String: Any] {
        var fields: [String: Any] = ["step": root.step, "alter": root.alter, "language": language, "naming": naming]
        if scale, let form {
            fields["form"] = form
            fields["pattern"] = scalePattern
            fields["octaves"] = octaves
        } else {
            fields["type"] = type ?? "major"
            fields["inversion"] = inversion
            fields["spacing"] = spacing
            fields["pattern"] = pattern
        }
        return fields
    }
}

/// A chord or a scale as it sounds, as music-core answers `reference.sounding` on piece 0: its notation, the keys a keyboard
/// marks with their names, the choices offered and the sound itself.
struct ReferenceSounding {
    var mei: String
    var keys: [Int]
    var names: [String]
    var low: Int
    var high: Int
    var score: PlaybackScore?
    /// A chord's position as it sounds (at most its last), its name and figures and the bass named.
    var inversion: Int?
    var title: String?
    var figure: String?
    var bass: String?
    var spacings: [String]
    var patterns: [String]

    init?(answer: String) {
        guard let object = facadeObject(answer), object["error"] == nil, let mei = object["mei"] as? String else { return nil }
        self.mei = mei
        let marked = object["keys"] as? [[String: Any]] ?? []
        keys = marked.compactMap { $0["pitch"] as? Int }
        names = marked.compactMap { $0["name"] as? String }
        low = object["keyboardLow"] as? Int ?? 48
        high = object["keyboardHigh"] as? Int ?? 83
        score = PlaybackScore.read(answer)
        inversion = object["inversion"] as? Int
        title = object["title"] as? String
        figure = object["figure"] as? String
        bass = object["bass"] as? String
        spacings = object["spacings"] as? [String] ?? []
        patterns = object["patterns"] as? [String] ?? []
    }

    /// The keys for the small keyboard.
    var sound: ReferenceCard.Sound {
        ReferenceCard.Sound(id: "sounding", title: "", notes: names, pitches: keys, low: low, high: high)
    }
}

extension ReferenceController {
    /// Chords and scales open on C major the first time they are shown, the chord and the scale from one root.
    func loadSounding(language: String, naming: String) async {
        if chords == nil {
            await loadChord(nil, type: nil, language: language, naming: naming)
        }
        if scales == nil {
            await loadScale(chords?.chord?.root, form: nil, language: language, naming: naming)
        }
        await sound(language: language, naming: naming)
    }

    /// A root for both the chord and the scale.
    func pickRoot(_ root: ReferenceRoot, language: String, naming: String) async {
        await loadChord(root, type: nil, language: language, naming: naming)
        await loadScale(root, form: nil, language: language, naming: naming)
        await sound(language: language, naming: naming)
    }

    /// A chord ("type") or a scale ("form") from the root chosen.
    func pick(type: String? = nil, form: String? = nil, language: String, naming: String) async {
        if let type {
            await loadChord(nil, type: type, language: language, naming: naming)
        }
        if let form {
            await loadScale(nil, form: form, language: language, naming: naming)
        }
        await sound(language: language, naming: naming)
    }

    /// A change of how it sounds, heard at once while the music plays, else waiting for Play.
    func setSounding(_ change: (inout SoundingChoice) -> Void, language: String, naming: String) async {
        change(&sounding)
        await sound(language: language, naming: naming)
    }

    /// Play or Pause.
    func playSounding() async {
        if playing == "chords" {
            pause()
        } else {
            await listen("chords", sounded?.score, loop: sounding.loop)
        }
    }

    /// The loop on or off, heard at once while the music plays.
    func loopSounding() async {
        sounding.loop.toggle()
        if playing == "chords" {
            await listen("chords", sounded?.score, loop: sounding.loop)
        }
    }

    /// Asks music-core for the chord or scale as chosen, and plays it again if it was playing.
    private func sound(language: String, naming: String) async {
        guard let root = (sounding.scale ? scales?.scale?.root : chords?.chord?.root) ?? chords?.chord?.root else { return }
        let request = facadeRequest(sounding.request(root: root, type: chords?.chord?.type, form: scales?.scale?.form,
                                                                language: language, naming: naming))
        let text = await MusicCore.run { PieceCore.sendWithoutPiece(.referenceSounding, request) }
        guard let next = ReferenceSounding(answer: text) else { return }
        sounded = next
        if let inversion = next.inversion {
            sounding.inversion = inversion
        }
        if playing == "chords" {
            await listen("chords", next.score, loop: sounding.loop)
        }
    }
}
