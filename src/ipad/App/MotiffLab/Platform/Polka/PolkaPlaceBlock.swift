import SwiftUI

/// The place in the middle of the shelf (kit rules, «Полка „Место в центре“», 23.12; canvas PS-01…PS-08, B-41, B-118,
/// R-01, T-01), one frame of one size in every state, so nothing beside it moves:
/// - taken: a solid `edge` frame filled `band`; «^» on the left opens the place's panel (`panel`, `down` while it is open),
///   the cross on the right lets the place go (`clear`), and between them its name in the musician's hand over its bars. A
///   place that goes by its bars alone, «10–13», has no second line (T-01); a recording's segment has its length over
///   its times and no panel. With a `state`, what is on for the place («звучит только ритм») stands under the name in the
///   bars' place (B-41, B-49);
/// - offered: the same frame dashed with a «+», the phrase or the line at the cursor; the whole of it is one button that
///   takes it (`take`);
/// - plain words with no frame: why it waits, or that nothing is chosen (a recording, B-118); nothing at all while what to
///   offer is not known.
/// It is `size.shelf-place` wide, or `size.shelf-place-long` where a piece `hasLongName` and the shelf has the room
/// (PolkaShelfLayout): there an own name longer than `place-name-long` characters goes on two lines, in the usual width it
/// ends in «…». VoiceOver reads the place in the words the caller gives («Выбрано: такты 9–16»).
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

    let place: Place
    /// What VoiceOver reads for the place.
    let spoken: String
    /// «Снять место», of a place taken.
    var clear: PolkaAction?
    /// Opens or closes the place's panel; nil where the place has none.
    var panel: PolkaAction?
    var panelOpen = false
    /// Takes the place offered.
    var take: (() -> Void)?
    /// What is on for the place and changes how it sounds; VoiceOver hears it in `spoken`, the caller's.
    var state: String?
    var hasLongName = false
    /// The room of the name between «^» and the cross, grown with the text size so that «Фраза 12» is never cut: the usual
    /// one and the long name's.
    @ScaledMetric(relativeTo: .body) private var room = PolkaSize.shelfPlace - PolkaPlaceBlock.sides
    @ScaledMetric(relativeTo: .body) private var longRoom = PolkaSize.shelfPlaceLong - PolkaPlaceBlock.sides

    /// «^» on the left and the cross on the right, or their empty places.
    static let sides = PolkaMeasure.placeOpenWidth + PolkaMeasure.placeClearWidth
    /// Narrower than the usual only where the whole shelf is (a window of 320).
    static let leastWidth = sides + PolkaSize.touchMin
    private var width: CGFloat { (hasLongName ? longRoom : room) + Self.sides }

    /// Whether a piece whose places have these names takes the long form (Andrei, 23.12: one width for the whole piece).
    nonisolated static func hasLongName(_ names: [String]) -> Bool {
        names.contains { $0.count > PolkaMeasure.placeNameWide }
    }

    /// Whether an own name goes on two lines, in the long form's room.
    nonisolated static func long(_ name: String) -> Bool {
        name.count > PolkaMeasure.placeNameLong
    }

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
                taken { lines(name, detail, own: false) }
            case .phrase(let name, let detail):
                taken { lines(name, detail, own: true) }
            case .offered(let name, let detail, let own):
                offered { lines(name, detail, own: own) }
            }
        }
        .frame(minWidth: Self.leastWidth, idealWidth: width, maxWidth: width)
        .frame(minHeight: PolkaSize.reach)
    }

    // MARK: - The two frames

    private func taken<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return HStack(spacing: 0) {
            if let panel {
                Button(action: panel.perform) {
                    face(words: words) {
                        PolkaIcon(panelOpen ? .down : .up, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.textMuted)
                    }
                }
                .buttonStyle(PolkaPlaceBlockStyle())
                .accessibilityLabel(spoken)
                .accessibilityHint(panel.title)
                .accessibilityIdentifier("ml-place")
            } else {
                face(words: words) { EmptyView() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
            }
            if let clear {
                Button(action: clear.perform) {
                    PolkaIcon(.x, size: PolkaMeasure.iconShelfQuiet).foregroundStyle(PolkaColor.textMuted)
                        .frame(width: PolkaMeasure.placeClearWidth)
                        .frame(minHeight: PolkaSize.reach, maxHeight: .infinity)
                }
                .buttonStyle(PolkaPlaceBlockStyle())
                .help(clear.title)
                .accessibilityLabel(clear.title)
            }
        }
        .background(PolkaColor.band, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) }
        // As high as its words, not as the row it stands in.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func offered<Words: View>(@ViewBuilder words: () -> Words) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let dash = StrokeStyle(lineWidth: PolkaMeasure.placeEdge, dash: [PolkaMeasure.placeOfferDash, PolkaMeasure.placeOfferDashGap])
        return Button { take?() } label: {
            HStack(spacing: 0) {
                face(words: words) { EmptyView() }
                PolkaIcon(.plus, size: PolkaMeasure.iconShelfQuiet).foregroundStyle(PolkaColor.ink)
                    .frame(width: PolkaMeasure.placeClearWidth)
            }
        }
        .buttonStyle(PolkaPlaceBlockStyle())
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, style: dash).allowsHitTesting(false) }
        .accessibilityLabel(spoken)
        .accessibilityIdentifier("ml-place-offer")
    }

    /// The sign at the left in its own room, and the words in the middle of theirs.
    private func face<Words: View, Sign: View>(@ViewBuilder words: () -> Words, @ViewBuilder sign: () -> Sign) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) { sign() }.frame(width: PolkaMeasure.placeOpenWidth)
            words().frame(maxWidth: .infinity)
        }
        .frame(minHeight: PolkaSize.reach)
        .contentShape(Rectangle())
    }

    // MARK: - The words

    /// The name over the bars or over the place's `state`; bars alone are the name, in the app's own face.
    private func lines(_ name: String, _ detail: String, own: Bool) -> some View {
        VStack(spacing: PolkaSpace.xxs) {
            if own, Self.long(name) {
                // Two lines only in the long form's room (`ViewThatFits`), else one that ends in «…».
                ViewThatFits(in: .horizontal) {
                    Text(name).polkaText(PolkaType.handPlaceLong).lineLimit(2)
                        .multilineTextAlignment(.center)
                        .frame(minWidth: longRoom, idealWidth: longRoom)
                    Text(name).polkaText(PolkaType.handPlace).lineLimit(1)
                }
                .foregroundStyle(PolkaColor.pencil)
            } else {
                Text(name).polkaText(own ? PolkaType.handPlace : PolkaType.tempo)
                    .foregroundStyle(own ? PolkaColor.pencil : PolkaColor.ink)
                    // Bars are never cut: «Строка 101–108» goes on two lines.
                    .lineLimit(own ? 1 : 2)
                    .multilineTextAlignment(.center)
            }
            if let state {
                Text(state).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    // Wider than the name's room, under «^» and the cross, whose signs stand higher (B-41): on one line.
                    .padding(.horizontal, -PolkaSpace.md)
            } else if !detail.isEmpty {
                Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
            }
        }
    }
}

/// A part of the place's frame as a button: `surface-2` while pressed.
struct PolkaPlaceBlockStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            configuration.label
                .background(state.pressed ? PolkaColor.surface2 : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.xl))
                .contentShape(Rectangle())
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
        }
    }
}

/// The shelf's middle, the same on the notes and on a recording: the place (`PolkaPlaceBlock`, given `hasLongName` as this
/// is) between the arrow back and the arrow forward, which stay under the finger whatever the place says.
struct PolkaShelfMiddle<Back: View, Place: View, Forward: View>: View {
    var hasLongName = false
    @ViewBuilder let back: () -> Back
    @ViewBuilder let place: () -> Place
    @ViewBuilder let forward: () -> Forward

    var body: some View {
        Row(hasLongName: hasLongName, content: HStack(spacing: PolkaSpace.xs) {
            back()
            place()
            forward()
        })
        // Larger, the words would leave the shelf no room for its targets.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Inside the text's limit, so that the longer form is measured at the size the words are drawn at.
    private struct Row<Content: View>: View {
        let hasLongName: Bool
        let content: Content
        @ScaledMetric(relativeTo: .body) private var longer = PolkaSize.shelfPlaceLong - PolkaSize.shelfPlace

        var body: some View {
            content.layoutValue(key: PolkaShelfLongerKey.self, value: hasLongName ? longer : 0)
        }
    }
}
