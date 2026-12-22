import SwiftUI

/// The hidden notes' part of the shelf's right (brief 4.9.3, 4.9.4, 6.8.8; canvas B-09, O-04): while the notes are
/// hidden, «Подсказки» (the hints in a popover over it, taken one at a time) and the one way out, «Показать ноты», in
/// brass; while they are open after a try, «Спрятать снова» in its place, the same place and hands by one action.
/// Nothing while nothing is hidden. The canvas puts the hints' (i) into the shelf's centre (B-09); the centre's set
/// never changes (brief 6.8.4 item 13), so it stands here.
struct PolkaHiddenShelf: View {
    /// What stands there.
    enum Item: Hashable {
        case hints
        case show
        case again
    }

    /// The items for the hiding's state: the hints and the way out while hidden, «Спрятать снова» while open after a
    /// try, none otherwise.
    nonisolated static func items(hidden: Bool, opened: Bool) -> [Item] {
        if hidden { return [.hints, .show] }
        return opened ? [.again] : []
    }

    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    @State private var hintsOpen = false

    var body: some View {
        ForEach(Self.items(hidden: hiding.hidden, opened: hiding.opened), id: \.self) { item in
            switch item {
            case .hints: hintsButton
            case .show: showButton
            case .again: againButton
            }
        }
        // The hints belong to the hidden place: their popover goes when the notes show.
        .onChange(of: hiding.hidden) { _, hidden in
            if !hidden { hintsOpen = false }
        }
    }

    private var hintsButton: some View {
        PolkaShelfIconButton(icon: .info, title: text["polkaPiece.hidden.hints"], selected: hintsOpen,
                             size: CGSize(width: PolkaSize.touchMin, height: PolkaSize.touchMin),
                             iconSize: PolkaMeasure.iconLarge) {
            if !hintsOpen { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
            hintsOpen.toggle()
        }
        .accessibilityIdentifier("ml-hidden-hints")
        .polkaPopover(isPresented: $hintsOpen, arrowEdge: .bottom) {
            PolkaHiddenHints(hiding: hiding, text: text)
        }
    }

    /// «Показать ноты»; for an own phrase VoiceOver hears whose («Показать ноты фразы 3», O-04).
    private var showButton: some View {
        let own = hiding.ownName
        let spoken = own.map { text.format("polkaPiece.hidden.show.phrase", $0) } ?? text["polkaPiece.hidden.show"]
        return Button(text["polkaPiece.hidden.show"], action: hiding.show)
            .buttonStyle(PolkaBrassButtonStyle())
            .accessibilityLabel(spoken)
            .accessibilityIdentifier("ml-hidden-show")
    }

    private var againButton: some View {
        Button(text["polkaPiece.hidden.again"], action: hiding.hideAgain)
            .buttonStyle(PolkaBrassButtonStyle())
            .accessibilityHint(text["polkaPiece.hidden.again.hint"])
            .accessibilityIdentifier("ml-hidden-again")
    }
}

/// The hints of the hidden place (brief 4.9.3; canvas B-09): «Берите по одной, в любом порядке» over the rows, from the
/// lightest; a row taken has the tick and «взята», and under it what the hint says in words (the key, the chords, the
/// first notes' names, with the app's doubt). One taken on a visit before shows its words and is drawn in the notes
/// only when touched again. While music-core has not answered, or answers no hint here, a line says so.
struct PolkaHiddenHints: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let hints = hiding.hints
        VStack(alignment: .leading, spacing: 0) {
            Text(text[hints.isEmpty ? emptyKey : "polkaPiece.hidden.hints.lead"])
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.touchMin)
            ForEach(hints, id: \.self) { hint in row(hint) }
        }
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity), alignment: .leading)
        .accessibilityIdentifier("ml-hidden-hints-list")
    }

    private var emptyKey: String {
        hiding.understanding == nil ? "polkaPiece.hidden.hints.reading" : "polkaPiece.hidden.hints.none"
    }

    private func row(_ hint: TryFirst.Hint) -> some View {
        let taken = hiding.taken(hint)
        let words = hiding.words(hint)
        let title = text["polkaPiece.hidden.hint.\(hint.rawValue)"]
        return Button { hiding.take(hint) } label: {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                        .opacity(taken ? 1 : 0)
                    Text(title).polkaText(PolkaType.label).foregroundStyle(taken ? PolkaColor.text2 : PolkaColor.ink)
                        .multilineTextAlignment(.leading)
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
        .accessibilityLabel(title)
        .accessibilityValue([taken ? text["polkaPiece.hidden.hint.taken"] : "", words?.spoken ?? ""].filter { !$0.isEmpty }.joined(separator: ". "))
        .accessibilityIdentifier("ml-hidden-hint-\(hint.rawValue)")
    }
}

/// A brass button with words on the shelf (canvas B-09, O-04: «Показать ноты»): `brass` under `on-brass` words in the
/// `label` style in an `edge` frame, `control` high, corners `radius.md`; pressed, the playing Play's pressed brass.
struct PolkaBrassButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
            configuration.label
                .polkaText(PolkaType.label)
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(PolkaColor.onBrass)
                .padding(.horizontal, PolkaSpace.lg)
                .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.control)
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
