import SwiftUI

/// The hints of the hidden place, opened by «Подсказка» on the shelf (canvas B-09), or in the card of «Спрятать ноты» where the way back has its place
/// (PolkaPieceShelfBack; brief 4.9.3): «Берите по одной, в любом
/// порядке» over the rows, first the place's rhythm in sound, which is no hint to take but «Ритм без высоты» on and off
/// (brief 4.4.12), then music-core's hints from the lightest; a row taken has the tick and «взята», and under it what
/// the hint says in words (the key, the chords, the first notes' names, with the app's doubt). One taken on a visit
/// before shows its words and is drawn in the notes only when touched again. While music-core has not answered, or
/// answers no hint here, a line says so.
struct PolkaHiddenHints: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    @ObservedObject var rhythm: PolkaRhythmModel
    let text: UIText
    /// Why the sound cannot answer yet, for the rhythm in sound.
    let soundWaits: String?

    var body: some View {
        let hints = hiding.hints
        VStack(alignment: .leading, spacing: 0) {
            if !hints.isEmpty { line("polkaPiece.hidden.hints.lead") }
            soundRow
            ForEach(hints, id: \.self) { hint in row(hint) }
            if hints.isEmpty { line(hiding.understanding == nil ? "polkaPiece.hidden.hints.reading" : "polkaPiece.hidden.hints.none") }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-hidden-hints-list")
    }

    private func line(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
    }

    /// «Ритм места, звуком»: the place sounds as its rhythm alone while the row has its tick; it waits for the sound.
    private var soundRow: some View {
        Button { rhythm.soundAlone(!rhythm.alone) } label: {
            title(text["polkaPiece.hidden.hint.rhythm"], ticked: rhythm.alone, colour: soundWaits == nil ? PolkaColor.ink : PolkaColor.nodata)
                .padding(PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaSelected(rhythm.alone)
        .polkaUnavailable(soundWaits)
        .accessibilityIdentifier("ml-hidden-hint-rhythm")
    }

    /// A row's tick, where it has one, and its name.
    private func title(_ words: String, ticked: Bool, colour: Color) -> some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                .opacity(ticked ? 1 : 0)
            Text(words).polkaText(PolkaType.label).foregroundStyle(colour)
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
                    title(name, ticked: taken, colour: taken ? PolkaColor.text2 : PolkaColor.ink)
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

/// The hints as their card over the shelf (canvas B-09), as wide as it is drawn where the screen has the room.
struct PolkaHintsCard: View {
    let hints: PolkaHiddenHints
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View { hints.frame(width: min(PolkaToolMeasure.hints, room ?? .infinity)) }
}

/// Which hand is hidden (brief 4.9.1: both, or one), the hints taken staying.
struct PolkaHiddenHands: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText

    var body: some View {
        PolkaSegments(name: text["polkaPiece.hidden.hands"], options: [
            PolkaOption(value: PlayerHands.left, title: text["polkaPiece.hands.left"]),
            PolkaOption(value: PlayerHands.both, title: text["polkaPiece.hands.both"]),
            PolkaOption(value: PlayerHands.right, title: text["polkaPiece.hands.right"]),
        ], selection: Binding(get: { hiding.closed.hands }, set: { hiding.setHands($0) }))
        .accessibilityIdentifier("ml-hidden-hands")
    }
}

/// The hiding on a bar for VoiceOver: a bar with hidden notes says so (E-closed-15); «Сыграл иначе» (brief 4.9.4, 6.8.8),
/// the action of the page's mark under the bar: while the notes are open after a try the bar's element says whether it
/// is marked and has the action that sets the mark or takes it off (`ClosedNotes.toggleDiffers` lets only the place's
/// bars be marked). It alone observes the hiding, so the notes' other elements are not built again with it.
struct PolkaHidingBar: ViewModifier {
    @ObservedObject var hiding: PolkaHiddenNotes
    let bar: Int
    /// Where the bar lies; nil before the piece's beats are read.
    let ticks: Range<Double>?
    let text: UIText

    func body(content: Content) -> some View {
        let said = hiding.spoken(bar: bar, ticks: ticks)
        if let said, hiding.hidden {
            content.accessibilityValue(said)
        } else if let said {
            let marked = hiding.closed.differs.contains(bar)
            content
                .accessibilityValue(said)
                .accessibilityAction(named: text[marked ? "polkaPiece.hidden.differs.off" : "polkaPiece.hidden.differs.on"]) {
                    hiding.toggleDiffers(bar)
                }
        } else {
            content
        }
    }
}
