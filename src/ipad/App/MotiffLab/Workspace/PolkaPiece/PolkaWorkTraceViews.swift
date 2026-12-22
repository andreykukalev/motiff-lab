import SwiftUI

/// The trace's strip over the notes' foot while the trace shows (brief 7.34: the trace is in the notes only on
/// request, so what shows says what it is and how it goes): «След работы», what the dotted lines mean in its (i), and
/// «Убрать». Among the notes' notices (PolkaPieceNotices); it alone observes the trace.
struct PolkaWorkTraceNotice: View {
    @ObservedObject var trace: PolkaWorkTrace
    let text: UIText

    var body: some View {
        if trace.shown {
            PolkaNotice(text: text["polkaPiece.trace"], detail: text["polkaPiece.trace.more"],
                        action: PolkaAction(title: text["polkaPiece.trace.hide"]) { trace.show(false) })
                .accessibilityIdentifier("ml-trace-notice")
        }
    }
}

/// «Здесь вы работали» (canvas B-106): the card of the stretch touched while the trace shows, at the notes' lower
/// right, above the strip (`lift`): where (an own phrase or part by its name in the musician's hand, its bars beside
/// it; `WorkTrace.name`), what was done there a line each, when last, and «Выбрать это место». No
/// count and no state of the place (brief 7.1 rule 19), and no next step advised (brief 4.3.17). A touch of the notes
/// outside every stretch closes it, as its cross does; VoiceOver's escape too.
struct PolkaWorkTraceCard: View {
    @ObservedObject var trace: PolkaWorkTrace
    @ObservedObject var strip: PolkaStripModel
    /// Observed for the musician's phrases, which name a stretch that is one of them.
    @ObservedObject var selection: SelectionModel
    /// The beat the piece's pickup starts on, for a stretch from the pickup («0.3–4»).
    let pickupBeat: Int?
    let text: UIText

    var body: some View {
        if let place = trace.opened {
            card(place)
                .frame(maxWidth: PolkaSize.panelWidth)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.bottom, PolkaSpace.sm + (strip.isOpen ? PolkaSize.strip - PolkaSize.stripRest : 0))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
    }

    private func card(_ place: WorkTracePlace) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let name = WorkTrace.name(place, phrases: selection.phrases, pickupBeat: pickupBeat, text)
        return VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(text["polkaPiece.trace.here"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                        .accessibilityAddTraits(.isHeader)
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        Text(name.name).polkaText(name.own ? PolkaType.handPlace : PolkaType.titleItem)
                            .foregroundStyle(name.own ? PolkaColor.pencil : PolkaColor.ink).lineLimit(1)
                        if !name.bars.isEmpty {
                            Text(name.bars).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(WorkTrace.spokenName(place, phrases: selection.phrases, text))
                }
                Spacer(minLength: 0)
                PolkaShelfIconButton(icon: .x, title: text["polkaPiece.trace.close"],
                                     size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin), action: trace.closeCard)
            }
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                ForEach(WorkTrace.lines(place, text), id: \.self) { line in
                    Text("• " + line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .accessibilityLabel(line)
                }
            }
            Button { trace.choose(place) } label: { Text(text["polkaPiece.trace.choose"]).frame(maxWidth: .infinity) }
                .buttonStyle(.polka(.main, place: .panel))
                .accessibilityIdentifier("ml-trace-choose")
        }
        .padding(PolkaSpace.lg)
        .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) }
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, trace.closeCard)
        .accessibilityIdentifier("ml-trace-card")
    }
}

/// What stage 3's tools add to a bar VoiceOver has in the notes (PolkaPieceNotes): while «Аккорды по кругу» is on, the
/// bar's chord in words, «такт 2, ля минор» (B-49); while the trace shows, on a bar of a stretch worked at, what was
/// done there, with «Выбрать это место» as the bar's action (B-106). It alone observes the two models.
struct PolkaToolsBar: ViewModifier {
    @ObservedObject var chords: PolkaChordRound
    @ObservedObject var trace: PolkaWorkTrace
    /// The musician's phrases, which name a stretch that is one of them.
    let phrases: PiecePhrases?
    /// The bar's printed number and the tick it starts at.
    let bar: Int
    let tick: Double
    let text: UIText

    func body(content: Content) -> some View {
        let worked = trace.place(at: tick)
        let said = [chords.spoken(bar: bar), worked.map { Self.spoken($0, phrases: phrases, text) }].compactMap { $0 }.joined(separator: ". ")
        if let worked {
            content
                .accessibilityValue(said)
                .accessibilityAction(named: text["polkaPiece.trace.choose"]) { trace.choose(worked) }
        } else {
            content.accessibilityValue(said)
        }
    }

    /// A stretch worked at as VoiceOver reads it on its bars: «Здесь вы работали, такты 17–22: прослушали целиком,
    /// последний раз вчера»; an own phrase by its name, «Здесь вы работали, Фраза 2, такты 5–8: …».
    nonisolated static func spoken(_ place: WorkTracePlace, phrases: PiecePhrases?, now: Date = Date(), calendar: Calendar = .current,
                                   _ text: UIText) -> String {
        text.format("polkaPiece.trace.spoken", WorkTrace.spokenName(place, phrases: phrases, text),
                    WorkTrace.lines(place, now: now, calendar: calendar, text).joined(separator: ", "))
    }
}
