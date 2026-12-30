import SwiftUI

/// The place kept after the last arrow (kit rules, «Полка»; canvas NE-05…NE-09): the way back to the place left (PolkaWayBack), while there is
/// one, by its own name or its bars; else, while the place's notes are hidden, «Подсказка», which opens the hints (canvas B-09). Else it is
/// empty, and nothing beside it moves.
struct PolkaPieceShelfBack: View {
    /// For whether the sound has loaded, with the beats that name the place.
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var wayBack: PolkaWayBack
    /// For the place that stands now, and the phrases' names.
    @ObservedObject private var selection: SelectionModel
    @ObservedObject private var hiding: PolkaHiddenNotes
    /// The hints are open.
    @State private var hints = false

    init(session: PolkaPieceSession) {
        self.session = session
        wayBack = session.wayBack
        selection = session.score.selectionModel
        hiding = session.tools.hiding
    }

    var body: some View {
        if let stood = wayBack.leads, let words = Self.words(of: stood, phrases: selection.phrases, beats: session.player.barBeats, session.text) {
            PolkaShelfBackButton(name: words.name, own: words.own, title: session.text.format("polkaPiece.wayBack", words.spoken),
                                 unavailable: session.soundFailed ? nil : session.soundWaits, action: wayBack.go)
                .accessibilityIdentifier("ml-way-back")
        } else if Self.offersHints(hidden: hiding.hidden, leadsBack: wayBack.leads != nil) {
            PolkaShelfIconButton(icon: .info, title: session.text["polkaPiece.hidden.hint"], selected: hints,
                                 size: CGSize(width: PolkaSize.backButton, height: PolkaSize.reach)) { hints.toggle() }
                .polkaPopover(isPresented: $hints, arrowEdge: .bottom) {
                    PolkaHintsCard(hints: PolkaHiddenHints(hiding: hiding, rhythm: session.tools.rhythm, text: session.text, soundWaits: session.soundWaits))
                }
                .onDisappear { hints = false }
                .accessibilityIdentifier("ml-hints")
        }
    }

    /// Whether «Подсказка» stands here: the way back keeps its place, and the hints are then in the card of «Спрятать ноты» (PolkaToolsPanel).
    nonisolated static func offersHints(hidden: Bool, leadsBack: Bool) -> Bool { hidden && !leadsBack }

    /// What the way leads to: an own phrase by its name, else by its number alone, «2», «3б» (NE-07); any other place by its bars; the
    /// cursor alone by its beat. For VoiceOver in full: «Фраза 2, такты 5–8». nil before the beats are read.
    static func words(of stood: PolkaWayBack.Stood, phrases: PiecePhrases?, beats: BarBeats, _ text: UIText) -> (name: String, own: Bool, spoken: String)? {
        guard let place = stood.place?.ticks else {
            return beats.at(stood.cursor).map { ($0.text, false, $0.words(text)) }
        }
        if let phrase = phrases?.place(selected: place) {
            return (phrase.name.isEmpty ? phrase.number : phrase.name, true, phrase.spoken(in: beats, text))
        }
        return beats.address(of: place).map { ($0.text, false, $0.words(text)) }
    }
}
