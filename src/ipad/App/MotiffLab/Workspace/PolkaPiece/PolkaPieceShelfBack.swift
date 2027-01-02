import SwiftUI

/// The place kept after the last arrow (kit rules, «Полка»; canvas NE-05…NE-09): while the place's notes are hidden «Подсказка», which opens the
/// hints, which are nowhere else (canvas B-09), but the way to the cursor while that is out of sight; else the way back to the place left
/// (PolkaWayBack), while there is one, by its bars; else the way to the cursor out of sight, by its bar (NT-09). Else it is empty, and nothing beside it moves.
struct PolkaPieceShelfBack: View {
    /// For whether the sound has loaded, with the beats that name the place.
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject private var wayBack: PolkaWayBack
    /// For the place that stands now, and the phrases' names VoiceOver has.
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
        let beats = session.player.barBeats
        if Self.offersHints(hidden: hiding.hidden, cursorAway: wayBack.cursorAway != nil) {
            PolkaShelfIconButton(icon: .info, title: session.text["polkaPiece.hidden.hint"], selected: hints,
                                 size: CGSize(width: PolkaSize.backButton, height: PolkaSize.reach)) { hints.toggle() }
                .polkaPopover(isPresented: $hints, arrowEdge: .bottom) {
                    PolkaHintsCard(hints: PolkaHiddenHints(hiding: hiding, rhythm: session.tools.rhythm, text: session.text, soundWaits: session.soundWaits))
                }
                .onDisappear { hints = false }
                .accessibilityIdentifier("ml-hints")
        } else if !hiding.hidden, let stood = wayBack.leads, let words = Self.words(of: stood, phrases: selection.phrases, beats: beats, session.text) {
            button(words, unavailable: session.soundFailed ? nil : session.soundWaits)
        } else if let words = wayBack.cursorAway.flatMap({ Self.words(ofCursor: $0, beats: beats, session.text) }) {
            button(words)
        }
    }

    private func button(_ words: (shown: String, spoken: String), unavailable: String? = nil) -> some View {
        PolkaShelfBackButton(words: words.shown, title: session.text.format("polkaPiece.wayBack", words.spoken), unavailable: unavailable, action: wayBack.go)
            .accessibilityIdentifier("ml-way-back")
    }

    /// Whether «Подсказка» stands here: with the notes hidden, unless they were scrolled away from the cursor, whose way back comes first.
    nonisolated static func offersHints(hidden: Bool, cursorAway: Bool) -> Bool { hidden && !cursorAway }

    /// What the way leads to: «Назад к / тактам 4–8». For VoiceOver in full: «Фраза 2, такты 5–8». nil before the beats are read.
    static func words(of stood: PolkaWayBack.Stood, phrases: PiecePhrases?, beats: BarBeats, _ text: UIText) -> (shown: String, spoken: String)? {
        guard let place = stood.place?.ticks else { return nil }
        return beats.address(of: place).map { address in
            (shown(address, text), phrases?.place(selected: place)?.spoken(in: beats, text) ?? address.words(text))
        }
    }

    /// The bar the cursor is in, while it is out of sight: «Назад к / такту 25», and «такт 25» for VoiceOver. nil before the beats are read.
    static func words(ofCursor tick: Double, beats: BarBeats, _ text: UIText) -> (shown: String, spoken: String)? {
        beats.at(tick).map { at in
            let bar = BarSpan(at.bar, at.bar)
            return (shown(bar, text), bar.words(text))
        }
    }

    private static func shown(_ bars: BarSpan, _ text: UIText) -> String {
        bars.written(text, one: "polkaPiece.wayBack.bar", many: "polkaPiece.wayBack.bars")
    }
}
