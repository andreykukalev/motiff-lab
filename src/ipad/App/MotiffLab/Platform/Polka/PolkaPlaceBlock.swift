import SwiftUI

/// The place in the middle of the shelf (kit rules, «Полка „Место в центре“», 29.12; canvas NT-02, NT-04, PS-07, B-41, B-118,
/// R-01), one frame of one size, `size.shelf-place` wide, in every state, so nothing beside it moves:
/// - taken: a solid `edge` frame filled `band`; the flag on the left puts the place in the bookmarks or takes it out (`flag`),
///   the cross on the right lets the place go (`clear`), and between them its name in the musician's hand over its bars. A
///   place that goes by its bars alone has them as its name, over `bars`, «такты»; a recording's segment has its length over
///   its times. Where it has a panel (`panel`) its words open it, with a small «^» beside their second line, «v» while it is
///   open. With a `state`, what is on for the place («звучит только ритм») stands under the name in the bars' place (B-41, B-49);
/// - offered: the same frame dashed with a «+» on the right, the phrase or the line at the cursor; the whole of it is one button
///   that takes it (`take`);
/// - plain words with no frame: why it waits, or that nothing is chosen (a recording, B-118); nothing at all while what to
///   offer is not known.
/// A name longer than its room ends in «…» (kit, 28.12). VoiceOver reads the place in the words the caller gives.
struct PolkaPlaceBlock: View {
    enum Place: Equatable {
        /// Not known yet: the room alone.
        case unknown
        case words(String)
        case bars(name: String, bars: String)
        case phrase(name: String, bars: String)
        /// Not taken: `own`, the musician's phrase, in their hand; else the line of the notes.
        case offered(name: String, bars: String, own: Bool)
    }

    /// The place's bookmark: whether it has one, and what a touch does about it.
    struct Flag {
        let on: Bool
        let press: PolkaAction
    }

    let place: Place
    /// What VoiceOver reads for the place.
    let spoken: String
    /// «Снять место», of a place taken.
    var clear: PolkaAction?
    /// nil where the place has no bookmark to put: its room stays empty.
    var flag: Flag?
    /// Opens or closes the place's panel; nil where the place has none.
    var panel: PolkaAction?
    var panelOpen = false
    /// Takes the place offered.
    var take: (() -> Void)?
    /// The place offered stands out for a moment: filled `band`, its dashes `edge`.
    var pointed = false
    /// What is on for the place and changes how it sounds; VoiceOver hears it in `spoken`, the caller's.
    var state: String?
    /// The state is that a try stands in the piece there (B-39): green, with a dot.
    var tried = false
    /// The room of the words between the flag and the cross, grown with the text size so that «Фраза 12» is never cut.
    @ScaledMetric(relativeTo: .body) private var room = PolkaSize.shelfPlace - PolkaPlaceBlock.sides

    /// The flag on the left and the cross on the right, or their empty places.
    static let sides = 2 * PolkaMeasure.placeSide
    /// Narrower than the usual only where the whole shelf is (a window of 320).
    static let leastWidth = sides + PolkaSize.touchMin

    var body: some View {
        Group {
            switch place {
            case .unknown:
                Color.clear.accessibilityHidden(true)
            case .words(let words):
                Text(words).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .accessibilityLabel(spoken)
            case .bars(let name, let detail):
                taken { lines(name, detail, PolkaType.tempo.sized(PolkaShelfMeasure.placeBars), opens: panel != nil) }
            case .phrase(let name, let detail):
                taken { lines(name, detail, PolkaType.handPlace, opens: panel != nil) }
            case .offered(let name, let detail, let own):
                offered { lines(name, detail, own ? PolkaType.handPlace : PolkaType.tempo.sized(PolkaShelfMeasure.placeLine)) }
            }
        }
        .frame(minWidth: Self.leastWidth, idealWidth: room + Self.sides, maxWidth: room + Self.sides)
        .frame(minHeight: PolkaSize.reach)
    }

    // MARK: - The two frames

    private func taken<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return HStack(spacing: 0) {
            if let flag {
                side(flag.press) {
                    if flag.on {
                        PolkaSign(.bookmarkOn, size: CGSize(width: PolkaMeasure.iconShelf, height: PolkaMeasure.iconShelf))
                    } else {
                        PolkaIcon(.bookmark, size: PolkaMeasure.iconShelf)
                    }
                }
                .polkaSelected(flag.on)
                .accessibilityIdentifier("ml-place-flag")
            } else {
                Color.clear.frame(width: PolkaMeasure.placeSide, height: 0).accessibilityHidden(true)
            }
            if let panel {
                Button(action: panel.perform) { face(words: words) }
                    .buttonStyle(PolkaPlaceBlockStyle())
                    .accessibilityLabel(spoken)
                    .accessibilityHint(panel.title)
                    .accessibilityIdentifier("ml-place")
            } else {
                face(words: words)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
            }
            if let clear { side(clear) { PolkaIcon(.x, size: PolkaMeasure.iconShelfQuiet) } }
        }
        .background(PolkaColor.band, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) }
        // As high as its words, not as the row it stands in.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The flag's or the cross's button at a side of the frame, named by what it does.
    private func side<Icon: View>(_ action: PolkaAction, @ViewBuilder icon: () -> Icon) -> some View {
        Button(action: action.perform) {
            icon().foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaMeasure.placeSide)
                .frame(minHeight: PolkaSize.reach, maxHeight: .infinity)
        }
        .buttonStyle(PolkaPlaceBlockStyle())
        .help(action.title)
        .accessibilityLabel(action.title)
    }

    private func offered<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let dash = StrokeStyle(lineWidth: PolkaMeasure.placeEdge, dash: [PolkaMeasure.placeOfferDash, PolkaMeasure.placeOfferDashGap])
        return Button { take?() } label: {
            HStack(spacing: 0) {
                Color.clear.frame(width: PolkaMeasure.placeSide, height: 0)
                face(words: words)
                PolkaIcon(.plus, size: PolkaMeasure.iconShelfQuiet).foregroundStyle(PolkaColor.ink)
                    .frame(width: PolkaMeasure.placeSide)
            }
        }
        .buttonStyle(PolkaPlaceBlockStyle())
        .background(pointed ? PolkaColor.band : Color.clear, in: shape)
        .overlay { shape.strokeBorder(pointed ? PolkaColor.edge : PolkaColor.controlBorder, style: dash).allowsHitTesting(false) }
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("ml-place-offer")
    }

    private func face<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        words().frame(maxWidth: .infinity, minHeight: PolkaSize.reach).contentShape(Rectangle())
    }

    // MARK: - The words

    /// The name in `style` over the bars or over the place's `state`, with «^» beside them where a touch `opens` the panel.
    private func lines(_ name: String, _ detail: String, _ style: PolkaTextStyle, opens: Bool = false) -> some View {
        let own = style == PolkaType.handPlace
        return VStack(spacing: PolkaSpace.xxs) {
            Text(name).polkaText(style)
                .foregroundStyle(own ? PolkaColor.pencil : PolkaColor.ink)
                // Bars are never cut: in a large text they go on two lines.
                .lineLimit(own ? 1 : 2)
                .multilineTextAlignment(.center)
            HStack(spacing: PolkaSpace.xxs) {
                if let state {
                    if tried { Circle().fill(PolkaColor.trial).frame(width: PolkaShelfMeasure.tryDot, height: PolkaShelfMeasure.tryDot) }
                    Text(state).polkaText(PolkaType.labelSm).foregroundStyle(tried ? PolkaColor.trialWords : PolkaColor.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                } else if !detail.isEmpty {
                    Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
                if opens {
                    PolkaIcon(panelOpen ? .down : .up, size: PolkaShelfMeasure.up).foregroundStyle(PolkaColor.textMuted)
                }
            }
            // A state is wider than the name's room, under the flag and the cross, whose signs stand higher (B-41): on one line.
            .padding(.horizontal, state == nil ? 0 : -PolkaSpace.md)
        }
    }
}

/// A part of the place's frame as a button: `surface-2` while pressed.
struct PolkaPlaceBlockStyle: PolkaPressable {
    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .background(state.pressed ? PolkaColor.surface2 : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.xl))
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
    }
}

/// The shelf's middle, the same on the notes, a PDF and a recording: the place (`PolkaPlaceBlock`) between the arrow back and the
/// arrow forward, which stay under the finger whatever the place says. Where its room is less than it asks, as beside the way back
/// (PolkaShelfLayout), the arrows and what is between them give way first, and the place keeps its width. Over a PDF and for the two
/// rows of a draft compared (`whole`) what stands in it is one thing with no arrows of the shelf's, in the middle of the same room.
struct PolkaShelfMiddle<Back: View, Place: View, Forward: View>: View {
    var whole = false
    @ViewBuilder let back: () -> Back
    @ViewBuilder let place: () -> Place
    @ViewBuilder let forward: () -> Forward

    var body: some View {
        Group {
            if whole { PolkaShelfWholeRoom(content: row) } else { row }
        }
        // Larger, the words would leave the shelf no room for its targets.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var row: some View {
        HStack(spacing: 0) {
            back()
            between
            place().layoutPriority(1)
            between
            forward()
        }
    }

    private var between: some View {
        Color.clear
            .frame(minWidth: PolkaSpace.xxs, idealWidth: PolkaSpace.xs, maxWidth: PolkaSpace.xs)
            .frame(height: 0)
            // Last in the row: else the gaps take their usual width first and the arrows at their least no longer fit beside them.
            .layoutPriority(-1)
            .accessibilityHidden(true)
    }
}

/// A PDF's pages between their arrows, or a draft's two rows, in the room the notes' middle takes, at every size of text, so the shelf folds alike over both.
/// Its own view, inside the text's limit of `PolkaShelfMiddle`, as the place is.
private struct PolkaShelfWholeRoom<Content: View>: View {
    let content: Content
    @ScaledMetric(relativeTo: .body) private var room = PolkaSize.shelfPlace - PolkaPlaceBlock.sides

    var body: some View {
        let width = room + PolkaPlaceBlock.sides + 2 * (PolkaShelfMeasure.arrow + PolkaSpace.xs)
        content.frame(idealWidth: width, maxWidth: width)
    }
}
