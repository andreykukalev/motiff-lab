import SwiftUI

/// The window «Падающие ноты» on the piece screen (kit rules, «Окно над нотами»; canvas IN-05…IN-10): its bar in the top
/// bar's place (PolkaFallingBar) and what it shows in the notes' (PolkaFallingContent): the usual sheet with the lanes under
/// it (PolkaLanes). The shelf stays as it is: the place, Play, repeat and speed act on the same place.

/// Draws a screen by what the window shows (nil while it is closed), so that the screen is built again when that alone
/// changes and its session is not told.
struct PolkaFallingReader<Content: View>: View {
    @ObservedObject var window: PolkaFallingWindow
    @ViewBuilder let content: (_ shown: PolkaFallingWindow.View?) -> Content

    var body: some View { content(window.shown) }
}

/// The top bar's place: the usual bar, or the open window's: its two views, the place, «Закладки» by its sign and the ×.
struct PolkaFallingBar<Usual: View, Bookmarks: View>: View {
    let session: PolkaPieceSession
    @ObservedObject var window: PolkaFallingWindow
    let usual: Usual
    /// «Закладки» as the notes shown have it.
    let bookmarks: Bookmarks
    @State private var width = CGFloat.infinity
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, @ViewBuilder usual: () -> Usual, @ViewBuilder bookmarks: () -> Bookmarks) {
        self.session = session
        window = session.tools.window
        self.usual = usual()
        self.bookmarks = bookmarks()
    }

    private var text: UIText { session.text }
    /// Half the screen: no room for the place's name (canvas IN-50, IN-51).
    private var half: Bool { width < PolkaLaneMeasure.halfUnder }

    var body: some View {
        if window.open {
            PolkaWindowBar(height: PolkaSize.windowBar, close: PolkaAction(title: text["polkaLibrary.close"], perform: window.close)) {
                HStack(spacing: PolkaSpace.sm) {
                    views
                    Group {
                        if half { Color.clear } else { PolkaFallingPlace(session: session, selection: session.score.selectionModel) }
                    }
                    .frame(maxWidth: .infinity)
                    // The beats of the count and of the metronome stand over the place.
                    .overlay { count }
                    // A third of the screen has room for the two views alone.
                    if width >= PolkaBarMeasure.composerLeast { bookmarks.environment(\.polkaTopBarWidth, width) }
                    // The pencil's place beside the ×, empty until notes are edited here (canvas IN-05).
                    Color.clear.frame(width: PolkaSize.control, height: PolkaSize.touchMin).accessibilityHidden(true)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .polkaAway(away, slides: true)
            // The beats are still seen with the panels away, as in the usual bar.
            .overlay { if away { PolkaTopBeats(session.tools.counting).polkaStaysAsTheBarGoes() } }
            // A container of its own, else its id takes the place of its buttons'.
            .accessibilityElement(children: .contain)
            .accessibilityAction(.escape, window.close)
            .accessibilityIdentifier("ml-falling-bar")
        } else {
            usual
        }
    }

    private var views: some View {
        PolkaSourcePlate(name: text["polkaPiece.falling.view"]) {
            tab(.falling, text["polkaPiece.falling"])
            tab(.hands, text["polkaPiece.lanes.hands"])
        }
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func tab(_ view: PolkaFallingWindow.View, _ title: String) -> some View {
        let chosen = window.view == view
        return Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            window.show(view)
        } label: {
            Text(title).polkaText(PolkaType.label).lineLimit(1)
                .padding(.horizontal, half ? PolkaSpace.sm : PolkaSpace.md)
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPlateStyle(chosen: chosen, cornerRadius: PolkaRadius.lg))
        .polkaSelected(chosen)
    }

    private var count: some View {
        let counting = session.tools.counting
        return ZStack {
            PolkaBeatsCover(notes: counting.notes, take: counting.take)
            if !away { PolkaTopBeats(counting) }
        }
    }
}

/// The place in the window's bar: an own phrase by its name in hand with its bars, any other by its bars; with none chosen,
/// that none is (canvas IN-05, IN-08).
private struct PolkaFallingPlace: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel

    private var text: UIText { session.text }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            if let chosen = selection.selection {
                let words = session.phrases.words(of: chosen, titled: true)
                Text(words.name).polkaText(words.own ? PolkaType.handPlace : PolkaType.tempo)
                    .foregroundStyle(words.own ? PolkaColor.pencil : PolkaColor.ink)
                if !words.bars.isEmpty { muted(words.bars) }
            } else {
                muted(text["polkaPiece.falling.noPlace"])
            }
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isHeader)
    }

    private func muted(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
    }

    private var spoken: String {
        guard let chosen = selection.selection else { return text["polkaPiece.falling.noPlace"] }
        return session.phrases.place?.spoken(in: session.player.barBeats, text) ?? session.address(of: chosen).words(text)
    }
}

/// The notes' place under the window's bar: the usual sheet with the lanes under it. The notes' view stays the same view,
/// open or closed, with a lower room. The panels away, all stay where they are (BP-06).
struct PolkaFallingContent<Notes: View>: View {
    let shown: PolkaFallingWindow.View?
    let session: PolkaPieceSession
    /// Whether the notices are seen: the window has no map, on whose line they stand, so in it they stand at the foot, over the keys.
    let told: Bool
    let labelling: Bool
    @ViewBuilder let notes: Notes

    var body: some View {
        let window = session.tools.window
        GeometryReader { room in
            let share = room.size.width > room.size.height ? PolkaLaneMeasure.sheetWide : PolkaLaneMeasure.sheetTall
            VStack(spacing: 0) {
                notes.frame(height: shown == nil ? nil : room.size.height * share).frame(maxHeight: shown == nil ? .infinity : nil)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { _ in window.sheetResized() }
                if let shown {
                    PolkaLanes(shown: shown, window: window, roll: window.falling.roll, panels: session.tools.panels, player: session.player,
                               half: room.size.width < PolkaLaneMeasure.halfUnder, text: session.text, moveSound: session.moveSoundInWindow)
                }
            }
        }
        .overlay(alignment: .bottom) {
            if shown != nil, told {
                PolkaPieceLine(session: session, under: .window, labelling: labelling).padding(.bottom, PolkaSpace.sm).polkaCatches()
            }
        }
    }
}
