import SwiftUI

/// The place in the middle of the shelf (kit rules, «Полка „Место в центре“», 29.12; canvas NT-02, NT-04, PS-07, B-41, B-118,
/// R-01), one frame of one size, `size.shelf-place` wide, in every state, so nothing beside it moves:
/// - taken: filled `on` with no frame; the flag on the left puts the place in the bookmarks or takes it out (`flag`),
///   the cross on the right lets the place go (`clear`), and between them its bars over its name, or its name
///   over what is on for it («звучит только ритм»; B-41, B-49). Where it has a panel (`panel`) its words open it;
/// - a row of a draft's sheet: its name over its bars, with a small «^» beside them, «v» while the list is open;
/// - offered: the same frame dashed with a «+» on the right, the bars of the phrase or the line at the cursor; the whole of it is one button
///   that takes it (`take`);
/// - plain words with no frame: why it waits, or that nothing is chosen (a recording, B-118); nothing at all while what to
///   offer is not known.
/// A name longer than its room ends in «…» (kit, 28.12). VoiceOver reads the place in the words the caller gives.
struct PolkaPlaceBlock: View {
    enum Place: Equatable {
        /// Not known yet: the room alone.
        case unknown
        case words(String)
        /// A place of the notes: «Такты 4–8» over its name or what is on for it; nil for the bars alone.
        case place(bars: String, under: Under?)
        /// A draft's row: named by the app, and by the musician.
        case bars(name: String, bars: String)
        case phrase(name: String, bars: String)
        /// Not taken: the bars of the phrase or of the line of the notes over its name.
        case offered(bars: String, under: Under)
    }

    /// What stands under the bars, all but the try in the hand's face, as the canvas draws every one (IN-21, B-09, B-41, NE-27).
    enum Under: Equatable {
        /// What the place is, in `pencil`: its name, or «Строка» of the line offered.
        case name(String)
        /// What is on for it, in `ink`: «звучит только ритм», «+1 · с 21.».
        case said(String)
        /// A try stands in the piece there (B-39): green, with a dot.
        case tried(String)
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
    /// The place offered stands out for a moment: filled `on`.
    var pointed = false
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
            case .place(let bars, let under):
                taken { lines(bars, under: under) }
            case .bars(let name, let detail):
                taken { row(name, detail, own: false) }
            case .phrase(let name, let detail):
                taken { row(name, detail, own: true) }
            case .offered(let bars, let under):
                offered { lines(bars, under: under) }
            }
        }
        .frame(minWidth: Self.leastWidth, idealWidth: room + Self.sides, maxWidth: room + Self.sides)
        .frame(minHeight: PolkaSize.reach)
    }

    // MARK: - The two frames

    private func taken<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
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
        .polkaFace(on: true, in: shape)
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
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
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
        .polkaFace(on: pointed, quiet: true, in: shape)
        .overlay { if !pointed { shape.strokeBorder(PolkaColor.controlBorder, style: dash).allowsHitTesting(false) } }
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("ml-place-offer")
    }

    private func face<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        words().frame(maxWidth: .infinity, minHeight: PolkaSize.reach).contentShape(Rectangle())
    }

    // MARK: - The words

    private static let barsStyle = PolkaType.tempo.sized(PolkaShelfMeasure.placeBars)

    private func lines(_ bars: String, under: Under?) -> some View {
        VStack(spacing: PolkaSpace.xs) {
            // Bars are never cut: in a large text they go on two lines.
            Text(bars).polkaText(Self.barsStyle).foregroundStyle(PolkaColor.ink)
                .lineLimit(2)
                .minimumScaleFactor(PolkaBar.leastScale)
                .multilineTextAlignment(.center)
            switch under {
            case .name(let name):
                written(name, PolkaColor.pencil)
            case .said(let words):
                written(words, PolkaColor.ink)
            case .tried(let words):
                HStack(spacing: PolkaSpace.xxs) {
                    Circle().fill(PolkaColor.trial).frame(width: PolkaShelfMeasure.tryDot, height: PolkaShelfMeasure.tryDot)
                    Text(words).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.trialWords).lineLimit(2).multilineTextAlignment(.center)
                }
            case nil:
                EmptyView()
            }
        }
    }

    private func written(_ words: String, _ colour: Color) -> some View {
        Text(words).polkaText(PolkaType.handMark.sized(PolkaShelfMeasure.placeName)).foregroundStyle(colour)
            .lineLimit(1)
            .minimumScaleFactor(PolkaBar.leastScale)
    }

    /// A draft's row: its name, in the musician's hand where it is `own`, over its bars with «^» where a touch opens the list of the rows.
    private func row(_ name: String, _ detail: String, own: Bool) -> some View {
        VStack(spacing: PolkaSpace.xxs) {
            Text(name).polkaText(own ? PolkaType.handPlace : Self.barsStyle)
                .foregroundStyle(own ? PolkaColor.pencil : PolkaColor.ink)
                .lineLimit(own ? 1 : 2)
                .multilineTextAlignment(.center)
            HStack(spacing: PolkaSpace.xxs) {
                if !detail.isEmpty { Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1) }
                if panel != nil { PolkaIcon(panelOpen ? .down : .up, size: PolkaShelfMeasure.up).foregroundStyle(PolkaColor.textMuted) }
            }
        }
    }
}

/// A part of the place's frame as a button: `track` while pressed.
struct PolkaPlaceBlockStyle: PolkaPressable {
    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .background(state.pressed ? PolkaColor.track : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// The shelf's middle, the same on the notes, a PDF and a recording: the place (`PolkaPlaceBlock`) between the arrow back and the
/// arrow forward, which stay under the finger whatever the place says. Where its room is less than it asks (a window of 320) the place
/// gives way. Over a PDF and for the two rows of a draft compared (`whole`) what stands in it is one thing with no arrows of the shelf's,
/// in the same room.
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
        HStack(spacing: PolkaSpace.xs) {
            back()
            place()
            forward()
        }
    }
}

/// A PDF's pages between their arrows, or a draft's two rows, in the room the notes' middle takes, at every size of text, so the shelf folds alike over both.
/// Its own view, inside the text's limit of `PolkaShelfMiddle`, as the place is.
private struct PolkaShelfWholeRoom<Content: View>: View {
    let content: Content
    @ScaledMetric(relativeTo: .body) private var room = PolkaSize.shelfPlace - PolkaPlaceBlock.sides

    var body: some View {
        let width = room + PolkaPlaceBlock.sides + 2 * (PolkaSize.shelfStep + PolkaSpace.xs)
        content.frame(idealWidth: width, maxWidth: width)
    }
}
