import SwiftUI

/// The rules of «Фразы», pure (PolkaPhraseMapTests): its rows and which two are marked to stand side by side.
enum PolkaPhraseMap {
    /// The rows: every phrase in order, each divided one followed by its parts. The unmarked rest of the piece is no
    /// row (brief 4.3.18).
    static func rows(_ phrases: PiecePhrases?) -> [PhrasePlace] {
        (phrases?.units ?? []).flatMap { unit in [PhrasePlace(unit: unit)] + unit.parts.map { PhrasePlace(unit: unit, part: $0) } }
    }

    /// The rows marked after a touch of `place`: a marked one is unmarked; another is marked, in place of the one
    /// marked first when two are.
    static func marked(_ marked: [PhrasePlace], touching place: PhrasePlace) -> [PhrasePlace] {
        if marked.contains(place) { return marked.filter { $0 != place } }
        return Array((marked + [place]).suffix(2))
    }

    /// The rows marked before as they are among `rows` now, named or numbered anew; one whose place is no row any more is gone.
    static func still(_ marked: [PhrasePlace], in rows: [PhrasePlace]) -> [PhrasePlace] {
        marked.compactMap { mark in rows.first { $0.ticks == mark.ticks && ($0.part == nil) == (mark.part == nil) } }
    }

    /// The two marked rows in the piece's order, a phrase before its own parts; nil until two are marked.
    static func pair(_ marked: [PhrasePlace]) -> [PhrasePlace]? {
        guard marked.count == 2 else { return nil }
        return marked.sorted { one, other in
            one.ticks.lowerBound != other.ticks.lowerBound ? one.ticks.lowerBound < other.ticks.lowerBound : one.part == nil
        }
    }
}

/// «Фразы» (kit rules, «Знак своей фразы» and «Части фразы»; canvas F-04, F-06, F-12; brief 4.3.18), opened by «Фразы»
/// in «Ещё»: the musician's phrases in the piece's order, each row with its number by hand, its name, its
/// bars and its start in notes (the top staff). A touch of a row brings the notes to it; «Выбрать» makes it the place
/// and «Назвать» asks its name. The parts of a divided phrase stand under it, indented behind a `line` stripe. While
/// two rows are being marked (`marked`, «Две фразы рядом») a touch of a row marks it and the rows' own buttons are
/// away. With no phrases it says so and offers «Поставить границу», the pencil's boundary tool (PolkaMissingLine).
/// Nothing is counted or judged per phrase.
struct PolkaPhrasesPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    /// The rows marked to stand side by side; nil while none are being marked.
    @Binding var marked: [PhrasePlace]?
    /// «Назвать»: asks the name of a phrase or part.
    let name: (PhrasePlace) -> Void
    /// The pencil taken, to set the first phrases.
    let pencil: () -> Void
    /// From a window back to the notes a row touched goes to.
    @Environment(\.polkaPanelLeave) private var leave

    init(session: PolkaPieceSession, marked: Binding<[PhrasePlace]?>, name: @escaping (PhrasePlace) -> Void,
         pencil: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        _marked = marked
        self.name = name
        self.pencil = pencil
    }

    private var text: UIText { session.text }

    var body: some View {
        let rows = PolkaPhraseMap.rows(selection.phrases)
        if rows.isEmpty {
            empty
        } else {
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
            LazyVStack(spacing: 0) {
                // A row is its phrase or part by number, so an edit of the phrases keeps the other rows as they are.
                ForEach(rows, id: \.number) { place in
                    if place != rows.first { PolkaRule(colour: PolkaColor.hair) }
                    row(place)
                }
            }
            .background(PolkaColor.paper, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
            .accessibilityIdentifier("ml-phrases")
        }
    }

    /// No phrases yet: so said, with the pencil's tool that sets them, named as everywhere (brief 7.1 rule 19: what
    /// is missing in a few words and the action, no promise).
    private var empty: some View {
        PolkaMissingLine(words: text["polkaPiece.noOwnPhrases"],
                         action: PolkaAction(title: text["polkaPiece.fingers.markPhrase"], perform: pencil),
                         hint: text["polkaPiece.fingers.markPhrase.hint"])
            .accessibilityIdentifier("ml-phrases-empty")
    }

    private func row(_ place: PhrasePlace) -> some View {
        let chosen = session.phrases.place == place
        let isMarked = marked?.contains(place) == true
        return HStack(alignment: .center, spacing: PolkaSpace.xs) {
            Button { touch(place) } label: { face(place, marked: marked == nil ? nil : isMarked) }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
                .accessibilityLabel(place.spoken(in: session.player.barBeats, text))
                .accessibilityHint(text[marked == nil ? "polkaPiece.phrases.row.hint" : "polkaPiece.phrases.mark.hint"])
                .polkaSelected(marked == nil ? chosen : isMarked)
            if marked == nil { buttons(place) }
        }
        .padding(.leading, place.part == nil ? PolkaSpace.sm : PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .background(chosen || isMarked ? PolkaColor.surfaceSelected : Color.clear)
        .overlay(alignment: .leading) {
            if place.part != nil {
                Rectangle().fill(PolkaColor.line).frame(width: PolkaMeasure.phrasePartStripe).padding(.leading, PolkaSpace.sm)
            }
        }
        .accessibilityIdentifier(place.part == nil ? "ml-phrases-row" : "ml-phrases-part")
    }

    /// What a row shows of its phrase or part; while two are being marked (`marked` given), its mark before it.
    private func face(_ place: PhrasePlace, marked: Bool?) -> some View {
        let address = place.address(in: session.player.barBeats)
        return HStack(alignment: .center, spacing: PolkaSpace.sm) {
            if let marked { PolkaChoiceMark(chosen: marked) }
            Text(place.number).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil).lineLimit(1)
                .fixedSize()
                .frame(minWidth: PolkaMeasure.phraseRowNumber, alignment: .leading)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                if !place.name.isEmpty {
                    Text(place.name).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil).lineLimit(1)
                }
                Text(address.text).polkaText(PolkaType.caption)
                    .foregroundStyle(PolkaColor.textMuted).monospacedDigit().lineLimit(1)
                if let piece = session.score.piece {
                    PolkaExcerptStart(images: session.phrases.excerpts, key: PolkaExcerptImages.Key(
                        piece: piece.id, notes: session.score.renders.engravings, bars: PolkaExcerptImages.Key.start(of: address.bars),
                        semitones: session.score.keyModel.shown))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// «Выбрать» and «Назвать», each a touch target of its own (brief 4.3.18).
    private func buttons(_ place: PhrasePlace) -> some View {
        VStack(spacing: 0) {
            Button(text["polkaPiece.phrases.choose"]) { session.phrases.choose(place) }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityLabel(place.chooseTitle(text))
                .accessibilityIdentifier("ml-phrases-choose")
            Button { name(place) } label: {
                HStack(spacing: PolkaSpace.xs) {
                    PolkaIcon(.pencil, size: PolkaMeasure.iconSmall)
                    Text(text["polkaPiece.name"]).polkaText(PolkaType.labelSm).lineLimit(1)
                }
                .foregroundStyle(PolkaColor.ink)
                .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text.format(place.part == nil ? "polkaPiece.name.phrase" : "polkaPiece.name.part", place.number))
            .accessibilityIdentifier("ml-phrases-name")
        }
        .frame(minWidth: PolkaMeasure.phraseRowButtons)
        .fixedSize(horizontal: true, vertical: false)
    }

    /// A row touched: marked or unmarked while two are being marked, else the notes go to it.
    private func touch(_ place: PhrasePlace) {
        if let marked {
            self.marked = PolkaPhraseMap.marked(marked, touching: place)
        } else {
            session.phrases.showInNotes(place)
            leave?()
        }
    }
}

/// The foot of «Фразы» (canvas F-04, F-06, F-12): «Две фразы рядом» («Две фразы или части рядом» once a phrase is
/// divided), which starts marking two rows and is not offered while there is one row alone (kit rules, «Недоступное»:
/// an action that gives nothing is not shown; E-rule19-5); then «Показать рядом 2 и 5», which cannot act until two are marked, and
/// «Отмена».
struct PolkaPhrasesFooter: View {
    let phrases: PiecePhrases?
    @Binding var marked: [PhrasePlace]?
    let text: UIText
    /// The two marked rows shown side by side.
    let show: ([PhrasePlace]) -> Void

    var body: some View {
        let rows = PolkaPhraseMap.rows(phrases)
        // While two rows are being marked the foot stays, whatever happens to the phrases: «Отмена» is the way out.
        if rows.count > 1 || marked != nil {
            Group {
                if let marked {
                    marking(marked)
                } else {
                    Button { marked = [] } label: {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaIcon(.swap)
                            Text(text[rows.contains { $0.part != nil } ? "polkaPiece.compare.twoOrParts" : "polkaPiece.compare.two"])
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.polka(.normal))
                    .accessibilityIdentifier("ml-phrases-compare")
                }
            }
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .background(PolkaColor.paper)
            .overlay(alignment: .top) { PolkaRule() }
        }
    }

    private func marking(_ marked: [PhrasePlace]) -> some View {
        let pair = PolkaPhraseMap.pair(marked)
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(text.format("polkaPiece.compare.marked", text["polkaPiece.compare.markTwo"], String(marked.count)))
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            HStack(spacing: PolkaSpace.sm) {
                Button { if let pair { show(pair) } } label: {
                    HStack(spacing: PolkaSpace.sm) {
                        PolkaIcon(.swap)
                        Text(pair.map { text.format("polkaPiece.compare.show", $0[0].number, $0[1].number) } ?? text["polkaPiece.compare.show.none"])
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.polka(.main))
                .polkaUnavailable(pair == nil ? text["polkaPiece.compare.markTwo"] : nil)
                .accessibilityIdentifier("ml-phrases-compare-show")
                Button(text["polkaPiece.compare.cancel"]) { self.marked = nil }
                    .buttonStyle(.polka(.normal))
            }
        }
    }
}

/// «Фразы» in its place on the piece screen: the kit's panel with the row of what it lists («9 фраз · такты 1–39»,
/// canvas F-04; none while there are no phrases), the rows and the foot.
struct PolkaPhrasesPanelHost: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    let layout: PolkaPiecePanelLayout
    @Binding var marked: [PhrasePlace]?
    let name: (PhrasePlace) -> Void
    let pencil: () -> Void
    let show: ([PhrasePlace]) -> Void
    let close: () -> Void

    var body: some View {
        let text = session.text
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.phrases"], icon: nil, place: listed, text: text,
                            close: close) {
            PolkaPhrasesPanel(session: session, marked: $marked, name: name, pencil: pencil)
        } footer: {
            PolkaPhrasesFooter(phrases: selection.phrases, marked: $marked, text: text, show: show)
        }
        // Marked rows stay with the panel closed too, while the phrases may change (E-phrase-map-5).
        .onChange(of: selection.phrases, initial: true) { _, phrases in
            marked = marked.map { PolkaPhraseMap.still($0, in: PolkaPhraseMap.rows(phrases)) }
        }
    }

    /// What the panel lists: how many phrases, and the bars they cover.
    private var listed: PolkaPanelPlace? {
        guard let units = selection.phrases?.units, let first = units.first, let last = units.last else { return nil }
        let address = session.player.barBeats.address(of: first.onset..<last.end, bars: first.firstBar...max(last.lastBar, first.firstBar))
        return PolkaPanelPlace(name: session.text.count("polkaPiece.phraseCount", units.count), handwritten: false,
                               bars: address.text, barsSpoken: address.words(session.text), swatch: false)
    }
}
