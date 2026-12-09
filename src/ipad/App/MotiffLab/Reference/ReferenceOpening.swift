import Foundation

extension ReferenceController {
    /// Opens the Reference where `start` says: its tab, then its card, the circle loaded first so Тональности is ready
    /// when the player turns to it. Changes the mode, the cards, whether «Аккорды и гаммы» shows the chord or the scale
    /// (`sounding.scale`, as `openCard` sets it) and the explorer's texture.
    func open(_ start: ReferenceStart, language: String, naming: String) async {
        await load(language: language, naming: naming)
        switch start {
        case .keys:
            break
        case let .key(fifths, minor):
            await load(fifths: fifths, minor: minor, language: language, naming: naming)
        case let .chord(step, alter, type):
            mode = "chords"
            sounding.scale = false
            await loadChord(ReferenceRoot(step: step, alter: alter), type: type, language: language, naming: naming)
            await loadSounding(language: language, naming: naming)
        case let .chordType(type):
            mode = "chords"
            sounding.scale = false
            await loadSounding(language: language, naming: naming)
            await pick(type: type, language: language, naming: naming)
        case let .scale(form):
            mode = "chords"
            sounding.scale = true
            await loadSounding(language: language, naming: naming)
            await pick(form: form, language: language, naming: naming)
        case let .explorer(texture):
            mode = "explorer"
            explorer.texture = texture
            await loadExplorer(language: language, naming: naming)
        }
    }
}
