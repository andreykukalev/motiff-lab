import SwiftUI

/// The piece screen's top bar (kit rules, «Верхняя строка», 28.12 to 30.12; canvas B-75, NT-01, PD-09, PS-09, SP-06; `topbar` high):
/// the way out (PolkaTopBarWay) and right after it the open source and its notes (`pair`), in one place on the notes, a PDF and a
/// recording; the piece's title in `title-page` with its composer under it, in the middle of the bar, in an upright iPad's right
/// after the pair, on `paper` over a `hair` line; and the controls at its end (`trailing`: the pencil, «Ещё»), each always in its
/// place (PolkaBarPlace). In a window of half the screen the controls stand close together; in a third, and where the pair would leave the
/// title no room (`holdsPair`), the pair is not here but first in «Ещё» (`polkaSourceInMore`). While the
/// pencil's lens is on, its capsule stands in the title's place (`middle`), in the room between what stands before it
/// and the controls and never over them; on an upright iPad and in a window it takes the pair's room too (E-toprow-4). Nothing else of
/// the piece stands here: its key, metre and tempo are in «Сведения о
/// пьесе» (Andrei's answer 7 of 21.12). A title longer than its room is cut, the title alone and never a control's
/// name, whole for VoiceOver and a pointer (E-pupitr-top-1); it grows with the text to the first accessibility size, what
/// the bar has the height for (E-pupitr-top-4). The screen's state stands before the title on a light
/// plate, in the middle with it (`plate`; kit rules, «Состояние экрана светлой плашкой»), in half the screen and less under it (E-toprow-18). While the panels are away
/// (PolkaPanelsAway) the screen's frame carries it over the edge, all but the count before the music and the dots of the metronome, which
/// stay where they always stand (kit rules, «Скрыть панели», «Метроном»): in the middle of the bar, in the title's place. Not over what
/// closes by a × («Два места рядом»), whose title they would hide.
struct PolkaPieceTopBar<Trailing: View>: View {
    let title: String
    /// The title for VoiceOver where it writes bars in numerals («5–8» is said «такты 5–8»); nil: the title as shown.
    var titleSpoken: String?
    /// Under the title; nil where the library knows none, and on what is not the piece itself (two places side by side).
    var composer: String?
    /// The open source and its notes; nil where there is nothing to choose (`PolkaPieceMaterials.paired`).
    var pair: PolkaSourcePair?
    /// The screen's state told before the title: «Два места рядом», «Ноты показаны» (canvas B-08b,
    /// B-21): `ink` on a light `surface-3` plate, in the middle with the title.
    var plate: String?
    /// What stands in the title's place instead of it (the pencil's capsule), in the title's room alone.
    var middle: AnyView?
    /// The count before the music, whose beats stand in the title's place while it goes (PS-06); nil: none is counted here.
    var counting: PolkaCounting?
    let way: PolkaTopBarWay
    @ViewBuilder let trailing: Trailing
    @State private var width = CGFloat.infinity
    /// How wide the pair, the state's plate and the controls are, for `holdsPair`.
    @State private var pairWidth: CGFloat = 0
    @State private var plateWidth: CGFloat = 0
    @State private var controlsWidth: CGFloat = 0
    @Environment(\.polkaPanelsAway) private var away
    @Environment(\.polkaPieceList) private var pieces

    private var third: Bool { width < PolkaBarMeasure.composerLeast }
    /// Half the screen or less.
    private var half: Bool { width < PolkaBarMeasure.half }
    /// The title stands right after the pair, not in the middle of the bar.
    private var upright: Bool { width < PolkaBarMeasure.titleMiddleLeast }

    /// Whether a bar `width` wide has room for a pair `pair` wide beside controls `controls` wide: a third of the screen has none, and half
    /// of it keeps the title `titleLeast` of it, or what the plate under the title needs (`plate`).
    static func holdsPair(_ pair: CGFloat, in width: CGFloat, controls: CGFloat, plate: CGFloat = 0) -> Bool {
        if width < PolkaBarMeasure.composerLeast { return false }
        if width >= PolkaBarMeasure.half { return true }
        let before = PolkaSpace.sm + PolkaSize.control + PolkaSpace.sm + pair + PolkaSpace.xs
        return width - before - PolkaSpace.xs - controls - PolkaSpace.xs >= max(PolkaBarMeasure.titleLeast, plate)
    }

    /// Whether a bar `width` wide has room for «Закладки»: in a third of the screen it is the pencil's capsule's, or the plate's, while
    /// one stands there (`beside`; E-toprow-18).
    static func holdsBookmarks(in width: CGFloat, beside: Bool) -> Bool {
        width >= (beside ? PolkaBarMeasure.composerLeast : PolkaBarMeasure.bookmarksLeast)
    }

    var body: some View {
        let holds = Self.holdsPair(pairWidth, in: width, controls: controlsWidth, plate: plate == nil ? 0 : plateWidth)
        PolkaTopBarRow(leading: leading) {
            HStack(spacing: PolkaSpace.sm) {
                if case .library(let library) = way { PolkaLibraryButton(library: library, worded: width >= PolkaSize.libraryWordMin) }
                if case .back(let back) = way { PolkaPanelBackButton(back: back).padding(.leading, PolkaSpace.sm) }
                if let pair, holds, middle == nil || !upright { inset(pair) }
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .polkaAway(away, slides: true)
            heading
                // Two lines of the bar's height, the plate the second, have less room to grow.
                .dynamicTypeSize(...(half && plate != nil ? DynamicTypeSize.xLarge : .accessibility1))
                .opacity(middle == nil ? 1 : 0)
                .polkaAway(away || middle != nil, slides: true)
            ZStack {
                middle.polkaAway(away, slides: true)
                if let counted { PolkaBeatsCover(notes: counted.notes, take: counted.take, taken: middle != nil) }
            }
            HStack(spacing: half ? 0 : PolkaSpace.sm) {
                trailing.environment(\.polkaTopBarWidth, width).environment(\.polkaSourceInMore, holds ? nil : pair)
                    .environment(\.polkaBarHoldsBookmarks, Self.holdsBookmarks(in: width, beside: middle != nil || plate != nil))
                if case .close(let close) = way { PolkaCloseButton(title: close.title, close: close.perform) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { controlsWidth = $0 }
            .polkaAway(away, slides: true)
            ZStack {
                if let counted { PolkaTopBeats(counted, taken: middle != nil && !away).polkaStaysAsTheBarGoes() }
            }
        }
        .polkaCatches(overNotes: true)
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.sm)
        .padding(.trailing, half ? PolkaSpace.xs : PolkaBarMeasure.end)
        .frame(height: PolkaSize.topbar)
        .background {
            // How wide the pair and the plate are or would be, while that decides where the pair stands.
            if half, !third, let pair {
                inset(pair).dynamicTypeSize(...DynamicTypeSize.accessibility1).fixedSize()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pairWidth = $0 }
                    .hidden()
                if let plate {
                    state(plate).fixedSize().padding(.horizontal, PolkaSpace.sm).dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plateWidth = $0 }
                        .hidden()
                }
            }
        }
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// The counts whose beats stand here with the metronome's dots; nil where neither does.
    private var counted: PolkaCounting? {
        if case .library = way { counting ?? .nothing } else { counting }
    }

    /// The pair with the room round its words that this width has.
    private func inset(_ pair: PolkaSourcePair) -> PolkaSourcePair {
        var shown = pair
        if half { shown.inset = PolkaSpace.md }
        return shown
    }

    /// The title with its state before it and its composer under it; on the piece's own screens they open its list (PolkaTitleButton).
    private var heading: some View {
        HStack(spacing: PolkaSpace.md) {
            if let plate, !half { state(plate).fixedSize() }
            if case .library = way, let pieces {
                PolkaTitleButton(list: pieces, spoken: headingSpoken, centred: !leading, narrow: half, gap: headingGap) { name } under: { underName }
            } else {
                VStack(alignment: leading ? .leading : .center, spacing: headingGap) {
                    name
                    underName
                }
                .padding(.horizontal, PolkaSpace.sm)
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)
        .help(title)
    }

    /// The title begins at its room's start, right after the pair.
    private var leading: Bool { pair != nil && upright }

    private var headingGap: CGFloat { half && plate != nil ? PolkaSpace.xs : PolkaBarMeasure.composerGap }

    private var name: some View {
        Text(title).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink).lineLimit(1)
            .accessibilityLabel(titleSpoken ?? title)
            .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var underName: some View {
        if let plate, half {
            state(plate)
        } else if let composer, !composer.isEmpty, !third {
            Text(composer).polkaText(PolkaType.caption.sized(PolkaBarMeasure.composer)).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
        }
    }

    /// The words of the button: the composer where a narrow bar has no room for it too, and the state that stands under the title.
    private var headingSpoken: String {
        [titleSpoken ?? title, composer ?? "", half ? plate ?? "" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func state(_ plate: String) -> some View {
        Text(plate).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.ink).lineLimit(1)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.xs)
            .background(PolkaColor.surface3, in: Capsule())
            .accessibilityIdentifier("ml-notes-plate")
    }
}

/// The place of a control that this screen has not, or not now: kept empty, so the ones beside it stand in one place on the notes, a
/// PDF and a recording, which have not the eye.
struct PolkaBarPlace: View {
    var body: some View {
        Color.clear.frame(width: PolkaSize.control, height: PolkaSize.control).accessibilityHidden(true)
    }
}

/// How a piece's screen is left from its top bar (kit rules, «Верхняя строка»; IN-03).
enum PolkaTopBarWay {
    /// To the library, by the books at the left: on the notes, a PDF and a recording, and nowhere else.
    case library(PolkaAction)
    /// By «‹ К списку» at the left: two places of a label of different pieces, back to the list they were chosen in.
    case back(PolkaPanelBack)
    /// By the × at the right: what stands in the notes' place closes, and the notes are seen.
    case close(PolkaAction)
    /// By the × of what stands in the title's place (the sections' capsule): the bar has none of its own.
    case within
}

/// The books and «Библиотека» beside them; on a narrow screen the books alone, named for VoiceOver and a pointer.
private struct PolkaLibraryButton: View {
    let library: PolkaAction
    let worded: Bool

    var body: some View {
        Button(action: library.perform) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.library, size: worded ? PolkaBarMeasure.libraryIcon : PolkaBarMeasure.libraryIconAlone)
                if worded { Text(library.title).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, worded ? PolkaSpace.sm : 0)
            .frame(minWidth: PolkaSize.control, minHeight: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(library.title)
        .help(library.title)
    }
}

/// The top bar's row: the way to the library with the pair, the title, what stands over the title's room, the controls and the
/// beats, in the middle of the bar as the title is. The title is in the
/// middle of the whole bar, so it does not move with the controls (Andrei, 26.12, № 8); one too wide for that moves only as
/// far as its room between that and the controls asks, and is cut there; `leading`, it begins at its room's start. Controls that can be shorter (a recording's
/// name) leave it its width, or half of what the way out leaves.
struct PolkaTopBarRow: Layout {
    var leading = false

    /// The title's left edge in a bar, for a title `width` wide in its room between `from` and `to`.
    static func title(_ width: CGFloat, middle: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        max(from, min(middle - width / 2, to - width))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        // What stands over the title's room takes none of its own.
        let width = [0, 1, 3].map { sizes[$0].width }.reduce(2 * PolkaSpace.xs, +)
        return CGSize(width: proposal.width ?? width, height: proposal.height ?? sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let from = bounds.minX + subviews[0].sizeThatFits(.unspecified).width + PolkaSpace.xs
        let both = max(bounds.maxX - PolkaSpace.xs - from, 0)
        let controls = ProposedViewSize(width: both - min(subviews[1].sizeThatFits(.unspecified).width, both / 2), height: bounds.height)
        let room = ProposedViewSize(width: max(both - subviews[3].sizeThatFits(controls).width, 0), height: bounds.height)
        let (to, title) = (from + (room.width ?? 0), subviews[1].sizeThatFits(room).width)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        subviews[1].place(at: CGPoint(x: leading ? from : Self.title(title, middle: bounds.midX, from: from, to: to), y: bounds.midY), anchor: .leading, proposal: room)
        subviews[2].place(at: CGPoint(x: (from + to) / 2, y: bounds.midY), anchor: .center, proposal: room)
        subviews[3].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: controls)
        let beats = subviews[4].sizeThatFits(room).width
        subviews[4].place(at: CGPoint(x: Self.title(beats, middle: bounds.midX, from: from, to: to), y: bounds.midY), anchor: .leading, proposal: room)
    }
}
