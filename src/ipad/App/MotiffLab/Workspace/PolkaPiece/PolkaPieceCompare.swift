import SwiftUI

/// Two places of the piece side by side on its screen (kit «Полка», «Сравнение»; canvas F-07, F-19…F-24, B-21, BP-07; brief 4.3.18, 4.6.8):
/// the musician's phrases or parts, places the assistant was asked to show, or two places of a label. Over the notes' place, the notes' own view under it as it
/// was: what music-core says of the two and «Сыграть отличия», their notes one under the other (PolkaCompareSheet), and under them the
/// way to either place of the difference heard. The strip and the shelf stay, and the top bar's × is the way back. With the panels away the words and
/// buttons are too, and the notes stay where they were.
struct PolkaPieceCompare: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    /// The two, in the piece's order.
    let places: [Range<Double>]
    /// Back to the notes, at a bar's start.
    let toNotes: (Double) -> Void
    @StateObject private var model: PolkaComparisonModel
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .body) private var scale: Double = 1

    init(session: PolkaPieceSession, places: [Range<Double>], toNotes: @escaping (Double) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        self.places = places
        self.toNotes = toNotes
        _model = StateObject(wrappedValue: PolkaComparisonModel(session: session))
    }

    var body: some View {
        let looks = PolkaComparisonModel.Looks(places: places.map { PolkaPlaceBeside($0, in: session) }, notes: session.score.renders.engravings, semitones: session.score.keyModel.shown,
                                               written: model.written, width: width, size: scale)
        PolkaPanelsReader(panels: session.tools.panels) { away in
            VStack(spacing: 0) {
                PolkaCompareLine(model: model, heard: model.heard, session: session).polkaAway(away)
                PolkaSheetView(webView: model.sheet.view.webView)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                    .accessibilityIdentifier("ml-compare")
                PolkaCompareFoot(model: model, heard: model.heard, session: session, toNotes: toNotes).polkaAway(away)
            }
            .background { paper(looks.places, away: away) }
            .onChange(of: away, initial: true) { model.sheet.bare(away) }
        }
        .polkaOnPage()
        .task(id: looks) { await model.show(looks) }
        .modifier(PolkaCompareFollows(model: model, heard: model.heard, session: session))
        .onDisappear(perform: model.close)
    }

    /// The paper round the notes, which a touch puts the panels away by; for VoiceOver and Switch Control it says what stands here and does the same.
    private func paper(_ places: [PolkaPlaceBeside], away: Bool) -> some View {
        PolkaColor.page
            .overlay { PolkaCleanPaper(touched: session.tools.paperTouched) }
            .accessibilityElement()
            .accessibilityLabel(PolkaPlaceBeside.title(places, session.text))
            .modifier(PolkaPanelsAction(panels: session.tools.panels, text: session.text))
    }

    /// The top bar over them: the plate, the piece's title and the ×.
    @MainActor
    static func header(_ places: [Range<Double>], piece: String, session: PolkaPieceSession, close: @escaping () -> Void) -> some View {
        PolkaPieceTopBar(title: piece, plate: PolkaPlaceBeside.title(places.map { PolkaPlaceBeside($0, in: session) }, session.text),
                         way: .close(PolkaAction(title: session.text["polkaLibrary.close"], perform: close))) { EmptyView() }
    }
}

/// Tells the page what sounds, as it changes.
private struct PolkaCompareFollows: ViewModifier {
    @ObservedObject var model: PolkaComparisonModel
    @ObservedObject var heard: PolkaHeardAlone<PolkaComparison.Heard>
    @ObservedObject var session: PolkaPieceSession

    func body(content: Content) -> some View {
        content.onChange(of: model.sounding, initial: true) { _, now in model.follow(now) }
    }
}

/// Over the notes: what music-core says of the two, the way to see the second as written where it is shown in the first's key, and the main button.
private struct PolkaCompareLine: View {
    @ObservedObject var model: PolkaComparisonModel
    @ObservedObject var heard: PolkaHeardAlone<PolkaComparison.Heard>
    @ObservedObject var session: PolkaPieceSession

    private var text: UIText { session.text }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.lg) {
                HStack(spacing: PolkaSpace.sm) {
                    line.fixedSize()
                    asWritten
                }
                Spacer(minLength: 0)
                main
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                line.fixedSize(horizontal: false, vertical: true)
                PolkaFlow(spacing: PolkaSpace.sm) {
                    main
                    asWritten
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        .padding(.horizontal, PolkaCompareMeasure.edge)
        .padding(.vertical, PolkaSpace.md)
    }

    private var line: some View {
        Text(model.failed ? text["polkaPiece.compare.failed"] : model.comparison?.answer.line ?? "")
            .polkaText(PolkaType.label.sized(PolkaCompareMeasure.line)).foregroundStyle(PolkaColor.ink).monospacedDigit()
            .accessibilityLabel(model.failed ? text["polkaPiece.compare.failed"] : model.comparison?.answer.spoken ?? "")
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("ml-compare-line")
            .allowsHitTesting(false)
    }

    /// Also while it is shown so, for the way back.
    @ViewBuilder private var asWritten: some View {
        if model.written || model.comparison.map({ $0.answer.semitones != 0 }) == true {
            Button(text[model.written ? "polkaPiece.compare.moved" : "polkaPiece.compare.written"]) { model.written.toggle() }
                .buttonStyle(.polka(.text, sides: PolkaSpace.sm))
                .fixedSize()
        }
    }

    @ViewBuilder private var main: some View {
        if let comparison = model.comparison {
            let sounds = heard.sounding == comparison.main
            let title = text[comparison.mainTitle]
            Button(action: model.playMain) {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaIcon(sounds ? .pause : .play, size: PolkaMeasure.iconSmall)
                    Text(title).fixedSize()
                }
            }
            .buttonStyle(.polka(.normal))
            .polkaUnavailable(session.soundWaits)
            .accessibilityLabel(sounds ? text["polkaPiece.pause"] : title)
            .accessibilityIdentifier("ml-compare-play")
        }
    }
}

/// Under the notes, once a difference was heard: where it is in both places, while it sounds, and the way to each in the notes (canvas F-19).
private struct PolkaCompareFoot: View {
    @ObservedObject var model: PolkaComparisonModel
    @ObservedObject var heard: PolkaHeardAlone<PolkaComparison.Heard>
    let session: PolkaPieceSession
    let toNotes: (Double) -> Void

    var body: some View {
        if let met = model.met, let comparison = model.comparison {
            let bars = comparison.bars(of: met)
            PolkaFlow(spacing: PolkaSpace.sm) {
                if let step = model.step { sounds(bars, side: step.side) }
                ForEach(bars.compactMap { $0 }, id: \.bars) { place in
                    if let start = session.player.barBeats.span(bars: place.bars)?.lowerBound { way(place, start) }
                }
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .trailing)
            .padding(.horizontal, PolkaCompareMeasure.edge)
            .padding(.vertical, PolkaSpace.sm)
        }
    }

    /// «Звучит 3., потом 7.», and as the second sounds «Звучит 7.».
    private func sounds(_ bars: [BarSpan?], side: Int) -> some View {
        let still = bars[side...].compactMap { $0 }, text = session.text
        let words = { (each: [String]) in text.format(each.count == 2 ? "polkaPiece.compare.sounds.both" : "polkaPiece.compare.sounds", each) }
        return Text(words(still.map(\.text))).polkaText(PolkaType.body.bolder).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            .accessibilityLabel(words(still.map { $0.words(text) }))
            .frame(minHeight: PolkaSize.control)
            .allowsHitTesting(false)
    }

    private func way(_ place: BarSpan, _ start: Double) -> some View {
        Button { toNotes(start) } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(session.text.format("polkaPiece.compare.to", place.text)).monospacedDigit()
                PolkaIcon(.right, size: PolkaMeasure.iconSmall)
            }
            .fixedSize()
        }
        .buttonStyle(.polka(.normal))
        .accessibilityLabel(session.text.format("polkaPiece.compare.to.spoken", place.words(session.text)))
        .accessibilityIdentifier("ml-compare-to")
    }
}

/// «Спрятать панели» or «Показать панели» of what stands side by side, for VoiceOver and Switch Control: the sheet, which has it
/// among its actions (PolkaSheetElement), is under the two places.
struct PolkaPanelsAction: ViewModifier {
    @ObservedObject var panels: PolkaPanelsAway
    let text: UIText

    func body(content: Content) -> some View {
        content.accessibilityActions {
            Button(text[panels.away ? "polkaPiece.panels.show" : "polkaPiece.panels.hide"]) {
                if panels.away { panels.bringBack() } else { panels.hide() }
            }
        }
    }
}
