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
    /// Nothing of it is still to come or missing: only then is an answer with no parts one short paragraph, not a point.
    let isWhole: Bool
    /// «Указать композитора»; nil where the screen has no way to it.
    let details: (() -> Void)?
    /// From a window back to the notes, where what was touched shows.
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }
    private var words: PolkaAnswerWords { PolkaAnswerWords(answer: answer, text: text) }

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if answer.said == .offSubject {
                    Text(text["polkaPiece.assistant.offSubject"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    PolkaAnswerText(words: words, inlines: answer.lead, style: isWhole && answer.parts.isEmpty ? PolkaType.body : PolkaType.answerLead,
                                    show: show)
                    blocks(answer.more)
                    if answer.missing.contains(.composer) {
                        PolkaMissingLine(words: text["polkaPiece.assistant.noComposer"],
                                         action: details.map { PolkaAction(title: text["polkaPiece.assistant.setComposer"], perform: $0) })
                    }
                    if !answer.sources.isEmpty { sources }
                    ForEach(Array(answer.parts.enumerated()), id: \.offset) { index, part in self.part(part, index) }
                }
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
            ForEach(Array(part.actions.enumerated()), id: \.offset) { place, action in
                PolkaAnswerActionRow(session: session, sound: session.tools.answersSound, id: "\(exchange.id).\(index).\(place)", action: action,
                                     compared: exchange.compared ?? [])
            }
        }
        .padding(.top, PolkaSpace.xs)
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
        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
            switch block {
            case .text(let inlines): PolkaAnswerText(words: words, inlines: inlines, show: show)
            case .table(let table): PolkaAnswerTable(table: table, words: words, show: show)
            }
        }
    }

    private func show(_ place: BarSpan) {
        PolkaPieceAssistant(session).show(place)
        leave?.perform()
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

    var body: some View {
        switch action {
        case let .play(label, bars):
            row(label, bars, against: nil)
        case let .compare(label, bars, draft):
            if let kept = compared.first(where: { $0.draft == draft }) { row(label, bars, against: kept) }
        }
    }

    private func row(_ label: String, _ bars: AssistantAnswer.Place, against draft: AssistantComparedDraft?) -> some View {
        let text = session.text
        let sounding = sound.sounding == id
        return VStack(spacing: 0) {
            PolkaRule()
            PolkaAssistantActionButton(title: label, icon: sounding ? .pause : .play, dark: true) {
                PolkaPieceAssistant(session).hear(id, bars, against: draft)
            }
            .polkaUnavailable(session.soundWaits)
            .accessibilityLabel(draft == nil ? text.format("polkaPiece.assistant.play.spoken", bars.address?.words(text) ?? "") : label)
            .accessibilityValue(sounding ? text["polkaPiece.assistant.sounds"] : "")
        }
    }
}

/// A row of a card that does something (canvas B-24, B-04): at least 46 high, its icon in a circle of 28, black for one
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
                    .foregroundStyle(dark ? PolkaColor.paper : PolkaColor.ink)
                    .frame(width: PolkaMeasure.assistantDisc, height: PolkaMeasure.assistantDisc)
                    .background(dark ? (enabled ? PolkaColor.ink : PolkaColor.nodata) : PolkaColor.surface3, in: Circle())
                    .accessibilityHidden(true)
                Text(title).polkaText(PolkaType.label).foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if chevron { PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true) }
            }
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaMeasure.assistantRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
    }
}
