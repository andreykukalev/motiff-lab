import SwiftUI

/// What «Записать себя» holds in its card of «Инструменты» (canvas TL-02, O-03; kit rules, «Самозапись (O-03)»; behavior.ru.md, part 10): the record button with what it records,
/// the chosen place or the notes from the cursor on; what a take begins with, or «Пауза» of the one that is on (PolkaTakesCard); then the takes, the newest
/// first. With a place chosen, its own, with two or more of them «Новый и прежний подряд» after them, then under «Внутри фразы 2» those of the
/// stretches that lie whole inside it, each captioned with its stretch («Часть 2а», «5–6»; Andrei's answer 1 of 22.12, kit rules 108); with none, every take
/// of the piece with its stretch. No score, no count, no praise (rule 19).
struct PolkaTakesContents: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var takes: PolkaTakes
    @ObservedObject private var metronome = Metronome.shared
    /// The bar with the cursor.
    @State private var bar: Int?

    init(session: PolkaPieceSession) {
        self.session = session
        selection = session.score.selectionModel
        takes = session.tools.takes
    }

    private var text: UIText { session.text }

    /// Why no take can be recorded: a piece shown over another, which keeps none.
    private var waits: String? { takes.piece == nil ? text["polkaPiece.takes.shownOnly"] : nil }

    var body: some View {
        let title = title
        PolkaTakesCard(takes: takes, tempo: session.player.tempo, waits: waits, title: title.shown, detail: detail,
                       spoken: title.spoken.map { text.format("polkaPiece.takes.record", $0) } ?? title.shown, text: text) { list }
            .onReceive(session.player.$tick) { tick in
                let now = session.player.barNumber(at: tick)
                if now != bar { bar = now }
            }
    }

    /// What a take would be of: «Записать фразу 2», «Записать часть 2б», «Записать место», or «С 6., где курсор»; for VoiceOver the
    /// place or its bars in words.
    private var title: (shown: String, spoken: String?) {
        guard let chosen = selection.chosen else {
            guard let cursor = bar.map({ PolkaTakes.atCursor(bar: $0, text) }) else { return (text["polkaPiece.takes"], nil) }
            return (cursor.shown.prefix(1).uppercased() + cursor.shown.dropFirst(), cursor.spoken)
        }
        let named = session.placeName(chosen)?.lowercased(with: Locale(identifier: text.language))
        return (ownWords("polkaPiece.takes.recordCard") ?? text["polkaPiece.takes.recordCard"], named ?? session.address(of: chosen).words(text))
    }

    /// «Пока не нажмёте «Стоп»», and the click's tempo while the metronome clicks (B-48), its own though the notes play now: they stop for the take.
    private var detail: String {
        let until = text["polkaPiece.takes.untilStop"]
        guard metronome.running else { return until }
        return until + " · " + text.format("polkaPiece.takes.clickAt", text.perMinute(metronome.byItself, metronome.note))
    }

    /// The words of `key` for a place that is the musician's own phrase or part, by its number («Записать фразу 2»,
    /// «Внутри части 2б»: the key's `.phrase` or `.part`); nil for any other place.
    private func ownWords(_ key: String) -> String? {
        guard let own = PolkaHiddenNotes.ownName(of: selection.chosen, in: selection.phrases) else { return nil }
        return text.format(key + (own.contains(where: \.isLetter) ? ".part" : ".phrase"), own)
    }

    // MARK: - The takes

    @ViewBuilder private var list: some View {
        let groups = takes.groups
        if !groups.own.isEmpty {
            heading(selection.chosen.flatMap { session.placeName($0) } ?? text["polkaPiece.takes.heading"])
            rows(groups.own) { _ in nil }
        }
        if takes.newAndPrevious != nil {
            PolkaRule(colour: PolkaColor.hair)
            PolkaMoreItem(title: text["polkaPiece.takes.both"], sign: .icon(.swap), close: {}, action: takes.playNewAndPrevious)
                .polkaUnavailable(takes.busy(text))
                .accessibilityIdentifier("ml-takes-both")
        }
        if !groups.inside.isEmpty {
            if let chosen = selection.chosen {
                let own = ownWords("polkaPiece.takes.inside")
                heading(own ?? text.format("polkaPiece.takes.inside", session.address(of: chosen).text),
                        spoken: own == nil ? text.format("polkaPiece.takes.inside.spoken", session.address(of: chosen).words(text)) : nil)
                    .accessibilityIdentifier("ml-takes-inside")
            } else {
                heading(text["polkaPiece.takes.all"])
            }
            rows(groups.inside) { PolkaTakes.stretch(of: $0, phrases: selection.phrases, beats: session.player.barBeats, text) }
        }
    }

    private func heading(_ title: String, spoken: String? = nil) -> some View { PolkaTakesHeading(title: title, spoken: spoken) }

    private func rows(_ listed: [Take], stretch: @escaping (Take) -> (shown: String, spoken: String)?) -> some View {
        PolkaTakeRows(takes: takes, listed: listed, stretch: stretch, compares: true, text: text)
    }
}

/// The card's order, over notes and over a PDF alike: the record button, what a take begins with or its pause, what went wrong, the takes (`list`), and where they
/// are kept.
struct PolkaTakesCard<Takes: View>: View {
    @ObservedObject var takes: PolkaTakes
    /// The piece's tempo; nil over a PDF, with nothing to count or to sound.
    let tempo: TempoSetting?
    let waits: String?
    let title: String
    let detail: String
    let spoken: String
    let text: UIText
    @ViewBuilder let list: Takes

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaTakeRecordRow(takes: takes, waits: waits, title: title, detail: detail, spoken: spoken, text: text)
            if waits == nil { PolkaTakeChoices(takes: takes, tempo: tempo, text: text) }
            if let problem = takes.problem { PolkaTakeProblem(problem: problem, text: text) }
            list
            Text(text["polkaPiece.takes.note"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .polkaToolRow()
                .accessibilityIdentifier("ml-takes-kept")
        }
        // A container of its own, else its id takes the place of the rows'.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-takes-panel")
    }
}

/// The name of a group of takes in the card.
struct PolkaTakesHeading: View {
    let title: String
    var spoken: String?

    var body: some View {
        PolkaPanelHeading(title: title, spoken: spoken).padding(.horizontal, PolkaToolMeasure.lead).padding(.top, PolkaSpace.md).padding(.bottom, PolkaSpace.xs)
    }
}
