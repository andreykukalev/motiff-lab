import SwiftUI

/// The place's block on the shelf (kit rules, «Лист на пюпитре»; canvas PS-02, PS-04, R-01, P-01): the place by its
/// name in the musician's hand (`hand-place`; an own name longer than 11 characters on two lines in
/// `hand-place-long`, kit of 22.12) over its bars in `caption` (a recording's segment by its length over its
/// times; a place that goes by its bars alone, «10–13», has no second line, canvas T-01; with a `state`, what is on
/// for the place stands over the name in a small plate as wide as the block's words and chevron together, and the bars'
/// line gives it its room), and beside it the cross
/// that takes the place off, 52×64, the one way back to the clean sheet. With `panel`
/// the words are a button in a frame that opens the place's panel, a chevron beside the name (up while the panel is
/// closed, down while it is open, when the block is filled `surface-2`). With no place it says where the sound is in the
/// same two lines (a recording, «с 0:42», «запись, 3:18») or why it waits (`empty`), with no frame and no cross; the
/// notes' shelf shows no block then. VoiceOver reads the place in words the caller gives («Выбрано: такты 9–16»). The
/// block with its cross is `width` wide whatever it says, so its cross and what stands beside it never move as the
/// place changes (kit of 23.12: the notes' block 172, its cross always at one point).
struct PolkaPlaceBlock: View {
    enum Place: Equatable {
        case empty(hint: String)
        /// No place: where the sound is and what it is the sound of.
        case sound(name: String, detail: String)
        case bars(name: String, bars: String)
        case phrase(name: String, bars: String)
    }

    /// The width at the notes: the block's 172 and its cross.
    static let notesWidth = PolkaMeasure.shelfPlaceBlockWidth + PolkaMeasure.shelfIconButtonWidth

    let place: Place
    /// What VoiceOver reads for the place.
    let spoken: String
    /// «Снять место»: shown only while there is a place.
    let clear: PolkaAction
    /// Opens or closes the place's panel; nil where the place has none.
    var panel: PolkaAction?
    var panelOpen = false
    /// What is on for the place and changes how it sounds, as a small light plate over its name in the bars' place
    /// (canvas B-41: «звучит только ритм», B-49: «звучат аккорды»); nil for none. VoiceOver hears it in `spoken`, the
    /// caller's.
    var state: String?
    let width: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            if let panel, hasPlace {
                Button(action: panel.perform) { face(chevron: true) }
                    .buttonStyle(PolkaPlaceBlockStyle(open: panelOpen))
                    .accessibilityLabel(spoken)
                    .accessibilityHint(panel.title)
                    .accessibilityIdentifier("ml-place")
            } else {
                face(chevron: false)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(spoken)
            }
            if hasPlace {
                PolkaShelfIconButton(icon: .x, title: clear.title,
                                     size: CGSize(width: PolkaMeasure.shelfIconButtonWidth, height: PolkaSize.reach),
                                     action: clear.perform)
            }
        }
        .frame(width: width, alignment: .leading)
    }

    private var hasPlace: Bool {
        switch place {
        case .empty, .sound: return false
        case .bars, .phrase: return true
        }
    }

    /// The words, and the panel's chevron beside them, in the room the cross leaves.
    private func face(chevron: Bool) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            if hasPlace, let state { plate(state) }
            HStack(spacing: PolkaSpace.sm) {
                words
                Spacer(minLength: 0)
                if chevron {
                    PolkaIcon(panelOpen ? .down : .up, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
                }
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.reach, alignment: .leading)
    }

    @ViewBuilder private var words: some View {
        switch place {
        case .empty(let hint):
            Text(hint).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        case .sound(let name, let detail):
            lines(name, detail, style: PolkaType.label)
        case .bars(let name, let detail):
            placed(name, detail)
        case .phrase(let name, let detail):
            if state == nil, Self.long(name) {
                lines(name, detail, style: PolkaType.handPlaceLong, colour: PolkaColor.pencil, rows: 2)
            } else {
                placed(name, detail)
            }
        }
    }

    /// A place's name over its bars, or alone while its state's plate stands over it.
    @ViewBuilder
    private func placed(_ name: String, _ detail: String) -> some View {
        if state != nil {
            Text(name).polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.ink).lineLimit(1)
        } else {
            lines(name, detail, style: PolkaType.handPlace)
        }
    }

    /// The state's plate: light, `paper` in an `edge` outline, its words in `ink` (the kit names no token of its own
    /// for it: the nearest by name). On two lines in a large text, which grows as far as the shelf's brass button does; the
    /// shelf is as high as its highest group.
    private func plate(_ words: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        return Text(words).polkaText(PolkaType.small).foregroundStyle(PolkaColor.ink)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, PolkaSpace.xs)
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaSize.lineWidth) }
    }

    /// Whether the musician's own name goes on two lines in `hand-place-long` instead of being cut (kit rules of
    /// 22.12, «Новые токены»): one longer than `place-name-long` characters.
    static func long(_ name: String) -> Bool {
        name.count > PolkaMeasure.placeNameLong
    }

    /// The name over its detail; a place that goes by its bars alone («10–13», canvas T-01) has no detail and no
    /// second line.
    private func lines(_ name: String, _ detail: String, style: PolkaTextStyle, colour: Color = PolkaColor.ink, rows: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            Text(name).polkaText(style).foregroundStyle(colour).lineLimit(rows)
                .fixedSize(horizontal: false, vertical: true)
            if !detail.isEmpty {
                Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
            }
        }
    }
}

/// The block's frame as a button: on the shelf in a `control-border` frame, filled `surface-2` while pressed or while
/// its panel is open.
struct PolkaPlaceBlockStyle: ButtonStyle {
    let open: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(open: open, state: state) { configuration.label }
        }
    }

    static func look<Label: View>(open: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return label()
            .background(open || state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
    }
}
