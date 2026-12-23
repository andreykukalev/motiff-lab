import SwiftUI

/// What the hidden notes need beside the place on the shelf, in «Метка»'s place (brief 4.9.3, 4.9.4, 6.8.8; canvas B-09):
/// while the notes are hidden, «Подсказки» (the hints in a popover over it, taken one at a time, with which hand is
/// hidden); while they are open after a try, «Спрятать снова», the same place and hands by one action; else `usual`,
/// «Метка». The way out of the hiding, «Показать ноты», is on the shelf's right (PolkaPieceShelfTools). The canvas
/// draws the hints' (i) left of the arrows (B-09), in the slot the kit of 23.12 gives the metronome, so it stands here.
struct PolkaHiddenShelf<Usual: View>: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let rhythm: PolkaRhythmModel
    let text: UIText
    @ViewBuilder let usual: () -> Usual
    @State private var hintsOpen = false

    var body: some View {
        ZStack {
            switch PolkaHiddenShelfItem(hidden: hiding.hidden, opened: hiding.opened) {
            case .hints: hintsButton
            case .again: againButton
            case .usual: usual()
            }
        }
        // The hints belong to the hidden place: their popover goes when the notes show.
        .onChange(of: hiding.hidden) { _, hidden in
            if !hidden { hintsOpen = false }
        }
    }

    private var hintsButton: some View {
        PolkaShelfIconButton(icon: .info, title: text["polkaPiece.hidden.hints"], selected: hintsOpen) {
            if !hintsOpen { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
            hintsOpen.toggle()
        }
        .accessibilityIdentifier("ml-hidden-hints")
        .polkaPopover(isPresented: $hintsOpen, arrowEdge: .bottom) {
            PolkaHiddenHints(hiding: hiding, rhythm: rhythm, text: text)
        }
    }

    private var againButton: some View {
        PolkaShelfIconButton(icon: .eyeoff, title: text["polkaPiece.hidden.again"], hint: text["polkaPiece.hidden.again.hint"],
                             action: hiding.hideAgain)
            .accessibilityIdentifier("ml-hidden-again")
    }
}

/// What stands in «Метка»'s place on the shelf.
enum PolkaHiddenShelfItem {
    case hints
    case again
    case usual

    init(hidden: Bool, opened: Bool) {
        self = hidden ? .hints : opened ? .again : .usual
    }
}

/// The hints of the hidden place (brief 4.9.3; canvas B-09): which hand is hidden, where the notes hold the hands apart
/// (brief 4.9.1; here, since the shelf has no «Инструменты» while the notes are hidden); «Берите по одной, в любом
/// порядке» over the rows, first the place's rhythm in sound, which is no hint to take but «Ритм без высоты» on and off
/// (brief 4.4.12), then music-core's hints from the lightest; a row taken has the tick and «взята», and under it what
/// the hint says in words (the key, the chords, the first notes' names, with the app's doubt). One taken on a visit
/// before shows its words and is drawn in the notes only when touched again. While music-core has not answered, or
/// answers no hint here, a line says so.
struct PolkaHiddenHints: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    @ObservedObject var rhythm: PolkaRhythmModel
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let hints = hiding.hints
        VStack(alignment: .leading, spacing: 0) {
            if hiding.handsOffered { hands }
            if !hints.isEmpty { line("polkaPiece.hidden.hints.lead") }
            soundRow
            ForEach(hints, id: \.self) { hint in row(hint) }
            if hints.isEmpty { line(hiding.understanding == nil ? "polkaPiece.hidden.hints.reading" : "polkaPiece.hidden.hints.none") }
        }
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity), alignment: .leading)
        // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-hidden-hints-list")
    }

    private func line(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
    }

    /// Which hand is hidden (brief 4.9.1: both, or one), the hints taken staying.
    private var hands: some View {
        PolkaSegments(name: text["polkaPiece.hidden.hands"], options: [
            PolkaOption(value: PlayerHands.left, title: text["polkaPiece.hands.left"]),
            PolkaOption(value: PlayerHands.both, title: text["polkaPiece.hands.both"]),
            PolkaOption(value: PlayerHands.right, title: text["polkaPiece.hands.right"]),
        ], selection: Binding(get: { hiding.closed.hands }, set: { hiding.setHands($0) }))
        .accessibilityIdentifier("ml-hidden-hands")
    }

    /// «Ритм места, звуком»: the place sounds as its rhythm alone while the row has its tick.
    private var soundRow: some View {
        Button { rhythm.soundAlone(!rhythm.alone) } label: {
            title(text["polkaPiece.hidden.hint.rhythm"], ticked: rhythm.alone, dimmed: false)
                .padding(PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaSelected(rhythm.alone)
        .accessibilityIdentifier("ml-hidden-hint-rhythm")
    }

    /// A row's tick, where it has one, and its name.
    private func title(_ words: String, ticked: Bool, dimmed: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                .opacity(ticked ? 1 : 0)
            Text(words).polkaText(PolkaType.label).foregroundStyle(dimmed ? PolkaColor.text2 : PolkaColor.ink)
                .multilineTextAlignment(.leading)
        }
    }

    private func row(_ hint: TryFirst.Hint) -> some View {
        let taken = hiding.taken(hint)
        let words = hiding.words(hint)
        let name = text["polkaPiece.hidden.hint.\(hint.rawValue)"]
        return Button { hiding.take(hint) } label: {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                HStack(spacing: PolkaSpace.md) {
                    title(name, ticked: taken, dimmed: taken)
                    Spacer(minLength: PolkaSpace.sm)
                    if taken {
                        Text(text["polkaPiece.hidden.hint.taken"]).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                    }
                }
                if let words {
                    Text(words.shown).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, PolkaMeasure.iconSmall + PolkaSpace.md)
                }
            }
            .padding(.vertical, PolkaSpace.sm)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(name)
        .accessibilityValue([taken ? text["polkaPiece.hidden.hint.taken"] : "", words?.spoken ?? ""].filter { !$0.isEmpty }.joined(separator: ". "))
        .accessibilityIdentifier("ml-hidden-hint-\(hint.rawValue)")
    }
}

/// A brass button with words on the shelf (canvas B-09, O-04: «Показать ноты»): `brass` under `on-brass` words in the
/// `label` style in an `edge` frame, `control` high, corners `radius.md`; pressed, the playing Play's pressed brass. One
/// `width` whatever its words, which go on two lines in a large text and grow no further than the button holds: the
/// shelf's set never moves.
struct PolkaBrassButtonStyle: ButtonStyle {
    let width: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
            configuration.label
                .polkaText(PolkaType.label)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .foregroundStyle(PolkaColor.onBrass)
                .padding(.horizontal, PolkaSpace.xs)
                .frame(width: width)
                .frame(minHeight: PolkaSize.control, maxHeight: PolkaSize.reach)
                .fixedSize(horizontal: false, vertical: true)
                .background(state.pressed ? PolkaColor.statePlayPressed : PolkaColor.brass, in: shape)
                .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.controlBorderWidth) }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
        }
    }
}

/// «Сыграл иначе» on a bar for VoiceOver (brief 4.9.4, 6.8.8), the action of the page's mark under the bar: while the
/// notes are open after a try the bar's element says whether it is marked and has the action that sets the mark or
/// takes it off (`ClosedNotes.toggleDiffers` lets only the place's bars be marked). It alone observes the hiding, so
/// the notes' other elements are not built again with it.
struct PolkaDiffersBar: ViewModifier {
    @ObservedObject var hiding: PolkaHiddenNotes
    let bar: Int
    let text: UIText

    func body(content: Content) -> some View {
        if hiding.opened, hiding.differsOffered(bar) {
            let marked = hiding.closed.differs.contains(bar)
            content
                .accessibilityValue(marked ? text["closed.differs.word"] : "")
                .accessibilityAction(named: text[marked ? "polkaPiece.hidden.differs.off" : "polkaPiece.hidden.differs.on"]) {
                    hiding.toggleDiffers(bar)
                }
        } else {
            content
        }
    }
}
