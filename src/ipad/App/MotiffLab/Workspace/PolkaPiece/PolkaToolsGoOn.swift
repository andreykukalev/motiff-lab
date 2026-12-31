import SwiftUI

/// What a tool put in the notes or does stays while the musician goes to the list of the tools or to another of them (behavior.ru.md,
/// «‹ Инструменты»: «Переход ничего не отменяет»): the sign framed, a take that is heard. It
/// ends as the tools are closed or the notes are covered by the piece's PDF or a recording, or read at sight; the sign chosen is remembered, and framed again as «Знаки» opens; the names of the notes and the suggested fingers stay with their switch.
/// A take being recorded, its count too, is not the panel's: it goes on whatever opens or closes over the notes (instruction of 30 December,
/// part 10), and is kept as the notes themselves go from view.
/// The part of «Помощь в чтении» its open card shows is the one in the notes, and «Пальцы» also takes a touch of its place's notes for a digit.
struct PolkaToolsGoOn: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject var cards: PolkaToolCards
    @Binding var open: PolkaOpenPanel
    /// The notes are in their place with the panels round them.
    let notesSeen: Bool
    /// The panels are put away: the notes alone are on the screen.
    let away: Bool

    private var score: ScoreController { session.score }

    /// The panel open, seen or behind the notes.
    private var kept: PolkaPieceScreen.Panel? { open.kept }

    /// Whether what a tool does, but recording, goes on with `panel` open.
    nonisolated static func goesOn(with panel: PolkaPieceScreen.Panel?, notesSeen: Bool) -> Bool { panel?.isAmongTools == true && notesSeen }

    /// Whether a touch of a note asks for its digit: with the card of «Помощь в чтении» open on «Пальцы» (`help`), but not with the panels put away, where
    /// there is no row to choose it in.
    nonisolated static func takesNotes(with panel: PolkaPieceScreen.Panel?, help: ReadingHelp?, notesSeen: Bool, away: Bool) -> Bool {
        panel == .tools && help == .fingers && notesSeen && !away
    }

    /// The part of «Помощь в чтении» whose card is open; nil while it is folded.
    private var help: ReadingHelp? { cards.expanded.contains(.reading) ? cards.help : nil }

    func body(content: Content) -> some View {
        content
            .modifier(PolkaToolsCardsFollow(line: session.offers.line, cards: cards, open: open))
            .onAppear { cards.follow(session.tools, reading: score.reading.model) }
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen)) { _, on in
                if !on { session.tools.takes.stopPlaying() }
            }
            .onChange(of: notesSeen) { _, seen in if !seen { session.tools.takes.leave() } }
            .onChange(of: Self.goesOn(with: kept, notesSeen: notesSeen) ? help : nil, initial: true) { _, help in
                score.reading.turn(to: help)
                // The tools closed: they open again on the part that is in the notes, so opening them takes nothing away.
                if help == nil, let shown = score.reading.model.inNotes { cards.help = shown }
            }
            .onChange(of: Self.takesNotes(with: kept, help: help, notesSeen: notesSeen, away: away), initial: true) { _, takes in score.fingering.show(panel: takes) }
            // A note touched with «Пальцы» behind the notes brings it back: its digits are there (E-polka-panel-8).
            .onReceive(score.fingering.model.$picked.map { $0?.noteId }.removeDuplicates().dropFirst()) { note in
                if note != nil, score.fingering.model.taking == .panel { open.shown = .tools }
            }
    }
}

/// What the open panel is to the cards of «Инструменты», over the main notes and the others: a tool whose card opens with no place takes the
/// line with the cursor (PolkaToolsLine), and a window brought back by its button looks for a card that acts.
struct PolkaToolsCardsFollow: ViewModifier {
    let line: PolkaToolsLine
    @ObservedObject var cards: PolkaToolCards
    let open: PolkaOpenPanel

    /// The tools that need a place: those of the open cards, what is behind «Ритм места», «Взять в черновик» and «Имя или заметка», the chords of
    /// «Сыграть сразу», and the rhythm while it sounds alone, which has nothing without one.
    nonisolated static func needing(with panel: PolkaPieceScreen.Panel?, about: Set<PolkaTool>, rhythmSounds: Bool) -> Set<PolkaTool> {
        let behind: Set<PolkaTool> = switch panel {
        case .tools: about
        case .rhythmFacts: [.rhythm]
        case .takeDraft: [.draft]
        case .naming: [.naming]
        case .playNow, .byChords: [.chords]
        default: []
        }
        return behind.union(rhythmSounds ? [.rhythm] : [])
    }

    private var needing: Set<PolkaTool> { Self.needing(with: open.kept, about: cards.aboutPlace, rhythmSounds: cards.rhythmSounds) }

    func body(content: Content) -> some View {
        content
            // One more tool asks for a line; a place taken off with one open does not (E-toolsline-5).
            .onChange(of: needing, initial: true) { before, now in
                if now.isEmpty || !now.isSubset(of: before) { line.need(!now.isEmpty) }
            }
            .onChange(of: open.reopened) { _, _ in cards.reopened() }
    }
}
