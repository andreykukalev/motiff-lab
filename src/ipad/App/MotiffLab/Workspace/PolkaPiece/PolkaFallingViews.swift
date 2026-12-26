import SwiftUI

/// The window «Падающие ноты» on the piece screen (kit rules, «Окно над нотами»; canvas IN-05…IN-11): its bar in the top
/// bar's place (PolkaFallingBar) and what it shows in the notes' (PolkaFallingContent): the usual sheet with the lanes under
/// it (PolkaLanes), or the place's notes large with their size over them. The strip and the shelf stay as they are: the
/// place, Play, repeat and speed act on the same place.

/// Draws a screen by what the window shows (nil while it is closed), so that the screen is built again when that alone
/// changes and its session is not told.
struct PolkaFallingReader<Content: View>: View {
    @ObservedObject var window: PolkaFallingWindow
    @ViewBuilder let content: (_ shown: PolkaFallingWindow.View?) -> Content

    var body: some View { content(window.shown) }
}

/// The top bar's place: the usual bar, or the open window's: its three views, the place and the ×.
struct PolkaFallingBar<Usual: View>: View {
    let session: PolkaPieceSession
    @ObservedObject var window: PolkaFallingWindow
    let usual: Usual
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, @ViewBuilder usual: () -> Usual) {
        self.session = session
        window = session.tools.window
        self.usual = usual()
    }

    private var text: UIText { session.text }

    var body: some View {
        if window.open {
            PolkaWindowBar(close: PolkaAction(title: text["polkaLibrary.close"], perform: window.close)) {
                // The three views in one row and the place beside them; short of room the place gives way, then the row.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: PolkaSpace.sm) {
                        views
                        place.fixedSize().frame(maxWidth: .infinity)
                    }
                    HStack(spacing: PolkaSpace.sm) {
                        views
                        place.frame(minWidth: 0, idealWidth: PolkaSize.reach, maxWidth: .infinity)
                    }
                    PolkaDropdown(caption: text["polkaPiece.falling.view"], options: options, selection: shown, fitsAll: true)
                        .overlay { count }
                }
            }
            .polkaAway(away)
            // The count before the music is still seen with the panels away, as in the usual bar.
            .overlay { if away { count } }
            // A container of its own, else its id takes the place of its buttons'.
            .accessibilityElement(children: .contain)
            .accessibilityAction(.escape, window.close)
            .accessibilityIdentifier("ml-falling-bar")
        } else {
            usual
        }
    }

    private var views: some View {
        PolkaSegments(name: text["polkaPiece.falling.view"], options: options, selection: shown)
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var options: [PolkaOption<PolkaFallingWindow.View>] {
        [PolkaOption(value: .falling, title: text["polkaPiece.falling"]), PolkaOption(value: .hands, title: text["polkaPiece.lanes.hands"]),
         PolkaOption(value: .notes, title: text["polkaPiece.large.notes"])]
    }

    private var shown: Binding<PolkaFallingWindow.View> {
        Binding(get: { window.view }, set: { view in
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            window.show(view)
        })
    }

    /// The place's name, and over it the beats of the count while it goes.
    private var place: some View {
        PolkaFallingPlace(session: session, selection: session.score.selectionModel).overlay { count }
    }

    private var count: some View {
        PolkaCountCover(notes: session.tools.counting.notes, take: session.tools.counting.take)
    }
}

/// The place in the window's bar: an own phrase by its name in hand with its bars, any other by its bars; with none chosen
/// the bar of the sound's line, «с 1.», and that no place is chosen (canvas IN-05, IN-08).
private struct PolkaFallingPlace: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    /// The bar the sound's line is in; nil before the beats are read.
    @State private var bar: Int?

    private var text: UIText { session.text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            if let chosen = selection.selection {
                let words = session.phrases.words(of: chosen, titled: true)
                Text(words.name).polkaText(words.own ? PolkaType.handPlace : PolkaType.tempo)
                    .foregroundStyle(words.own ? PolkaColor.pencil : PolkaColor.ink)
                if !words.bars.isEmpty { muted(words.bars) }
            } else {
                if let bar { Text(from(bar)).polkaText(PolkaType.tempo).foregroundStyle(PolkaColor.ink) }
                muted(text["polkaPiece.falling.noPlace"])
            }
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isHeader)
        .onReceive(session.player.$tick.combineLatest(session.player.$ready).map { [player = session.player] tick, _ in player.barNumber(at: tick) }.removeDuplicates()) {
            bar = $0
        }
    }

    private func muted(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
    }

    private func from(_ bar: Int) -> String {
        bar == 0 ? session.placeWords.spokenFrom(bar) : text.format("polkaPiece.falling.from", BarSpan(bar, bar).text)
    }

    private var spoken: String {
        if let chosen = selection.selection {
            return session.phrases.place?.spoken(in: session.player.barBeats, text) ?? session.address(of: chosen).words(text)
        }
        return [bar.map(session.placeWords.spokenFrom), text["polkaPiece.falling.noPlace"]].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The size of the place's notes (canvas IN-11): smaller, larger and «Авто», which fits them to the screen. The panels
/// away, the row stays as clean paper, so the notes never move, and a touch of it brings the panels back.
private struct PolkaLargeSize: View {
    @ObservedObject var sizing: LargeNotesModel
    @ObservedObject var panels: PolkaPanelsAway
    let text: UIText

    var body: some View {
        let name = text["polkaPiece.zoom.notes"]
        HStack(spacing: PolkaSpace.sm) {
            PolkaZoomSteps(sign: .horiz, name: name,
                           smaller: PolkaAction(title: text.format("polkaPiece.zoom.smaller", name)) { sizing.shrink() },
                           larger: PolkaAction(title: text.format("polkaPiece.zoom.larger", name)) { sizing.grow() },
                           canShrink: sizing.fit?.smaller != nil, canGrow: sizing.fit?.larger != nil,
                           value: sizing.fit.map { text.format("polkaPiece.zoom.lines", $0.lines.formatted(.number.locale(text.locale))) } ?? "")
                .accessibilityIdentifier("ml-zoom-notes")
            PolkaAutoButton(title: text["polkaPiece.zoom.auto"], hint: text["polkaPiece.zoom.auto.hint"], isOn: sizing.size == .auto) {
                sizing.fitAgain()
            }
            .accessibilityIdentifier("ml-zoom-auto")
        }
        .polkaAway(panels.away)
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.xs)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.zoomRow, alignment: .trailing)
        .background(PolkaColor.paper)
        .overlay { if panels.away { PolkaCleanPaper(touched: panels.bringBack) } }
    }
}

/// The notes' place under the window's bar: the notes with their size over them, or the usual sheet with the lanes under it.
/// The notes' view stays the same view, open or closed, with a lower room. The panels away, all stay where they are (BP-06).
struct PolkaFallingContent<Notes: View>: View {
    let shown: PolkaFallingWindow.View?
    let session: PolkaPieceSession
    @ViewBuilder let notes: Notes

    var body: some View {
        let window = session.tools.window, panels = session.tools.panels, text = session.text
        let lanes = shown.flatMap { $0 == .notes ? nil : $0 }
        GeometryReader { room in
            let share = room.size.width > room.size.height ? PolkaLaneMeasure.sheetWide : PolkaLaneMeasure.sheetTall
            VStack(spacing: 0) {
                if shown == .notes { PolkaLargeSize(sizing: window.sizing, panels: panels, text: text) }
                notes.frame(height: lanes == nil ? nil : room.size.height * share).frame(maxHeight: lanes == nil ? .infinity : nil)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in window.sheetResized() }
                if let lanes {
                    PolkaLanes(shown: lanes, window: window, roll: window.falling.roll, panels: panels, player: session.player, text: text) {
                        session.moveSound(by: $0, inPlace: true)
                    }
                }
            }
        }
    }
}
