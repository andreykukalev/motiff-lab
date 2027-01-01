import SwiftUI

/// The assistant's answer (kit rules, «Ассистент в полную силу»; canvas B-24, B-24b, B-24c, B-24g, B-24i, B-24j): its
/// point first, what the piece lacks for it, then its parts, each with its heading, what it rests on, its words and
/// tables, and the actions that let hear them; an answer in one paragraph has its sources in a line under it, and one
/// that is not about music only the app's sentence. The app adds nothing of its own to what music-core checked.
struct PolkaAssistantAnswer: View {
    let session: PolkaPieceSession
    /// The exchange the answer is of, which its actions are named by and its compared drafts kept in.
    let exchange: AssistantExchange
    let answer: AssistantAnswer
    /// An answer with no parts is a point all the same, not one short paragraph: the app's own, and one still to come or broken off.
    let leads: Bool
    /// Where it is, while more of it is being written; nil once nothing is.
    let writing: String?
    /// «Указать композитора»; nil where the screen has no way to it.
    let details: (() -> Void)?
    /// Asks another of the app's own questions («Где ещё в пьесе»); nil in a conversation, which those answers stay out of.
    let ask: ((String) -> Void)?
    /// From a window back to the notes, where what was touched shows.
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }
    private var words: PolkaAnswerWords { PolkaAnswerWords(answer: answer, text: text) }

    var body: some View {
        PolkaAssistantCard {
            VStack(alignment: .leading, spacing: PolkaAssistantMeasure.gap) {
                if answer.said == .offSubject {
                    Text(text["polkaPiece.assistant.offSubject"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    PolkaAnswerText(words: words, inlines: answer.lead, style: leads || !answer.parts.isEmpty ? PolkaType.answerLead : PolkaType.body,
                                    show: show)
                    blocks(answer.more)
                    if answer.missing.contains(.composer) {
                        PolkaMissingLine(words: text["polkaPiece.assistant.noComposer"],
                                         action: details.map { PolkaAction(title: text["polkaPiece.assistant.setComposer"], perform: $0) })
                    }
                    if !answer.sources.isEmpty { sources }
                    ForEach(Array(answer.parts.enumerated()), id: \.offset) { index, part in self.part(part, index) }
                    if let actions = answer.actions { actionRows(actions, under: "") }
                    if !answer.listed.isEmpty { PolkaAnswerUnmark(session: session, places: answer.listed) }
                }
                if let writing { PolkaAssistantWaiting(words: writing) }
            }
        }
    }

    /// Both sources of a short answer, side by side while they fit.
    private var sources: some View {
        PolkaFlow(spacing: PolkaSpace.md, lineSpacing: PolkaSpace.sm) {
            ForEach(answer.sources, id: \.self) { PolkaAnswerSource(source: $0, text: text) }
        }
    }

    private func part(_ part: AssistantAnswer.Part, _ index: Int) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            // The source goes under a heading that leaves it no room.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                    heading(part).lineLimit(1).fixedSize()
                    Spacer(minLength: 0)
                    PolkaAnswerSource(source: part.source, text: text)
                }
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    heading(part).fixedSize(horizontal: false, vertical: true)
                    PolkaAnswerSource(source: part.source, text: text)
                }
            }
            if part.undetermined != nil { undetermined }
            blocks(part.blocks)
            actionRows(part.actions, under: "\(index).")
        }
        .padding(.top, PolkaSpace.xs)
    }

    /// `place`: where in the answer they stand, which with the exchange names what sounds.
    private func actionRows(_ actions: [AssistantAnswer.Action], under place: String) -> some View {
        ForEach(Array(actions.enumerated()), id: \.offset) { index, action in
            PolkaAnswerActionRow(session: session, sound: session.tools.answersSound, id: "\(exchange.id).\(place)\(index)", action: action,
                                 compared: exchange.compared ?? [], ask: ask)
        }
    }

    /// Empty for words that go on after a tool with no heading of their own.
    private func heading(_ part: AssistantAnswer.Part) -> some View {
        Text(part.heading).polkaText(PolkaType.answerHead).foregroundStyle(PolkaColor.ink).accessibilityAddTraits(.isHeader)
            .accessibilityHidden(part.heading.isEmpty)
    }

    /// «Приложение этого не определило» (canvas B-24i).
    private var undetermined: some View {
        HStack(spacing: PolkaMeasure.lackingGap) {
            PolkaIcon(.nodata, size: PolkaMeasure.lackingSign).foregroundStyle(PolkaColor.nodata).accessibilityHidden(true)
            Text(text["polkaPiece.assistant.undetermined"]).polkaText(PolkaType.basisTag).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func blocks(_ blocks: [AssistantAnswer.Block]) -> some View {
        ForEach(Array(blocks.enumerated()), id: \.offset) { index, block in
            switch block {
            case .text(let inlines): PolkaAnswerText(words: words, inlines: inlines, show: show)
            case .table(let table): PolkaAnswerTable(table: table, words: words, show: show)
            case let .rows(rows, chords):
                PolkaAnswerRows(session: session, sound: session.tools.answersSound, id: "\(exchange.id).rows\(index)", rows: rows, chords: chords)
            case .places(let places): PolkaAnswerPlaces(session: session, places: places.compactMap(\.address))
            }
        }
    }

    private func show(_ place: BarSpan) {
        PolkaPieceAssistant(session).show(place)
        leave?()
    }
}

/// An action under a part (canvas B-24b): «Сыграть 1–8», «Сыграть оба варианта», heard once with the chosen place left as
/// it is; pressed again while it sounds, it stops. A comparison whose draft was not kept is left out.
private struct PolkaAnswerActionRow: View {
    /// Observed for the sound that may not be ready yet.
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var sound: PolkaHeardAlone<String>
    let id: String
    let action: AssistantAnswer.Action
    let compared: [AssistantComparedDraft]
    let ask: ((String) -> Void)?
    /// From a window back to the notes.
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        switch action {
        case let .play(label, bars):
            row(label, spoken: session.text.format("polkaPiece.assistant.play.spoken", bars.address?.words(session.text) ?? "")) { hear(bars, against: nil) }
        case let .compare(label, bars, draft):
            if let kept = compared.first(where: { $0.draft == draft }) { row(label, spoken: label) { hear(bars, against: kept) } }
        case let .playAll(label, places):
            row(label, spoken: label) { PolkaPieceAssistant(session).hear(id, places) }
            if places.count == 2 { sideBySide(places) }
        case let .ask(label, question):
            if let ask {
                VStack(spacing: 0) {
                    PolkaRule()
                    PolkaAssistantActionButton(title: label, icon: .search, chevron: true) { ask(question) }
                }
            }
        }
    }

    /// Two places an answer is about can be seen one under the other (canvas B-21).
    private func sideBySide(_ places: [AssistantAnswer.Place]) -> some View {
        VStack(spacing: 0) {
            PolkaRule()
            PolkaAssistantActionButton(title: session.text["polkaPiece.compare.show.none"], icon: .swap, chevron: true) {
                PolkaPieceAssistant(session).showBeside(places)
                leave?()
            }
        }
    }

    private func hear(_ bars: AssistantAnswer.Place, against draft: AssistantComparedDraft?) {
        PolkaPieceAssistant(session).hear(id, bars, against: draft)
    }

    private func row(_ label: String, spoken: String, hear: @escaping () -> Void) -> some View {
        let sounding = sound.sounding == id
        return VStack(spacing: 0) {
            PolkaRule()
            PolkaAssistantActionButton(title: label, icon: sounding ? .pause : .play, dark: true, action: hear)
                .polkaUnavailable(session.soundWaits)
                .accessibilityLabel(spoken)
                .accessibilityValue(sounding ? session.text["polkaPiece.assistant.sounds"] : "")
        }
    }
}

/// A row of a card that does something (canvas B-24, B-04): at least 48 high, its icon in a circle of 28, black for one
/// that sounds, `chevron` for one that opens another screen.
struct PolkaAssistantActionButton: View {
    let title: String
    let icon: PolkaIconName
    var dark = false
    var chevron = false
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(icon, size: PolkaMeasure.moreIcon)
                    .foregroundStyle(dark ? PolkaColor.onInk : PolkaColor.ink)
                    .frame(width: PolkaAssistantMeasure.disc, height: PolkaAssistantMeasure.disc)
                    .background(dark ? (enabled ? PolkaColor.ink : PolkaColor.nodata) : PolkaColor.track, in: Circle())
                    .accessibilityHidden(true)
                Text(title).polkaText(PolkaType.label).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if chevron { PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true) }
            }
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaAssistantMeasure.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
    }
}
