import SwiftUI

/// What a tap on a guitar version's page opens (v1.9 и-3; UX «Гитара в приложении», «Выделение» and «Лист»; the mockup
/// g5-note), a card at the mark tapped, as every card at a mark (`DraftCardAtMark`): at a tablature's note, where it is
/// played and the other places it could take (`alternatives`); at a chord name, the shape the hand holds and, under a
/// capo, the chord it sounds. Opened, moved and closed by `GuitarViewModel` (`pickNote`, `pickChord`, `moveCard`,
/// `closeCard`); what it shows is music-core's `guitar.view`, nothing worked out here.
struct GuitarCard: Equatable {
    enum Subject: Equatable {
        /// A note of the version: its line, its time, its place and the others it could take.
        case note(GuitarViewAnswer.Note)
        /// A chord over the staff: as it sounds and as the hand holds it, the shape (nil when the answer draws none for
        /// it), and the capo's fret the shape is held over.
        case chord(GuitarViewAnswer.Chord, shape: GuitarViewAnswer.Shape?, capo: Int)
    }

    let subject: Subject
    /// The mark's bottom left on the page: the card opens under it, or above it where there is no room.
    var at: CGPoint

    /// When the note sounds, for its bar; nil for a chord.
    var onset: Double? {
        guard case .note(let note) = subject else { return nil }
        return note.onset
    }
}

/// The card's content, by its subject.
struct GuitarCardContent: View {
    let card: GuitarCard
    /// The printed number of the note's bar (`Player.barNumber` at `GuitarCard.onset`), for its head.
    let bar: Int?
    /// Whether the account has the guitar's Pro part (`GuitarViewModel.pro`).
    let pro: Bool
    let text: UIText

    var body: some View {
        switch card.subject {
        case .note(let note):
            GuitarNoteCard(note: note, bar: bar, pro: pro, text: text)
        case let .chord(chord, shape, capo):
            GuitarChordCard(chord: chord, shape: shape, capo: capo, text: text)
        }
    }
}

/// A tablature's note tapped (UX: «Касание ноты в табе показывает другие позиции этой ноты»): its line and bar, where it
/// is played now, and each other place music-core found for it; to look is free. «Поставить сюда» on each other place
/// would save the note there in a guitar draft (Pro, 2б): the draft comes with item и-4, so for now the button is shown
/// off, with the PRO tag and what it will do; without Pro, the reason as «Инструмент» gives it (E-guitar-22).
struct GuitarNoteCard: View {
    let note: GuitarViewAnswer.Note
    let bar: Int?
    let pro: Bool
    let text: UIText
    @EnvironmentObject private var account: Account

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(heading).dsType(.title).foregroundStyle(Color.ds("ink"))
                .accessibilityAddTraits(.isHeader)
            place(note.position, now: true)
            if note.alternatives.isEmpty {
                Text(text["guitar.noteCard.none"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(text["guitar.noteCard.others"]).overline()
                ForEach(note.alternatives, id: \.self) { other in
                    place(other, now: false)
                }
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                    ProTag()
                    Text(text[pro ? "guitar.placeHere.draft" : account.player == nil ? "guitar.placeHere.signIn" : "guitar.placeHere.pro"])
                        .dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// "Melody · bar 15", the line the note is in and its bar; the line alone before the bars are read.
    private var heading: String {
        let line = text["guitar.noteCard.\(note.voice == "bass" ? "bass" : "melody")"]
        return bar.map { [line, text.format("guitar.noteCard.bar", String($0))].joined(separator: " · ") } ?? line
    }

    /// A place on the neck: the one played now marked so, another with «Поставить сюда», off until the draft comes.
    private func place(_ position: GuitarViewAnswer.Position, now: Bool) -> some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Circle()
                .strokeBorder(Color.ds(now ? "accent" : "hairline-strong"), lineWidth: CGFloat.ds("stroke-icon"))
                .background(Circle().fill(now ? Color.ds("accent") : .clear).padding(CGFloat.ds("s-1")))
                .frame(width: CGFloat.ds("icon-m"), height: CGFloat.ds("icon-m"))
                .accessibilityHidden(true)
            Text(FretboardFrame.words(position, text)).dsType(.body).foregroundStyle(Color.ds("ink"))
            Spacer(minLength: CGFloat.ds("s-2"))
            if now {
                Text(text["guitar.noteCard.now"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            } else {
                Button(text["guitar.placeHere"]) {}
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .disabled(true)
                    .accessibilityHint(text[pro ? "guitar.placeHere.draft" : "guitar.placeHere.pro"])
            }
        }
        .frame(minHeight: CGFloat.ds("h-touch"))
        .accessibilityElement(children: now ? .combine : .contain)
        .accessibilityAddTraits(now ? .isSelected : [])
    }
}

/// A chord name tapped (UX: «касание буквы показывает схему»): the name as the hand holds it, found by the engine (and
/// not for certain where music-core says so), its diagram, and under a capo the chord it sounds («= Bm»).
struct GuitarChordCard: View {
    let chord: GuitarViewAnswer.Chord
    let shape: GuitarViewAnswer.Shape?
    let capo: Int
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                Text(chord.shape).dsType(.title).italic().foregroundStyle(Color.ds("ink"))
                if let sounds {
                    Text("= " + sounds).dsType(.title).italic().foregroundStyle(Color.ds("ink-2"))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Text(text[chord.uncertain ? "guitar.chordCard.unsure" : "guitar.chordCard.found"])
                .dsType(.caption).italic().foregroundStyle(Color.ds("ink-2"))
            if let shape {
                ChordDiagram(frets: shape.frets)
                    .frame(width: ChordDiagram.width, height: ChordDiagram.height)
                    .accessibilityElement()
                    .accessibilityLabel(ChordDiagram.words(shape.frets, text))
            } else {
                Text(text["guitar.chordCard.noShape"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
            if let sounds {
                Text(text.format("guitar.chordCard.sounds", String(capo), sounds))
                    .dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The chord it sounds under the capo, where that is another name; nil without a capo.
    private var sounds: String? {
        capo > 0 && chord.symbol != chord.shape ? chord.symbol : nil
    }
}

/// A chord shape's diagram as the legend draws it (Scripts/score/chord-legend.ts): six strings, string 6 at the left, four
/// frets from the fret it starts at (`baseFret`, the legend's rule), × over a string not played, ○ over an open one, a
/// dot for each finger; the nut thick where it starts at the nut, else the fret's number at the left.
struct ChordDiagram: View {
    /// String 6 to string 1, nil not played.
    let frets: [Int?]

    static let strings = 6
    static let shown = 4
    static var gap: CGFloat { CGFloat.ds("s-5") }
    static var width: CGFloat { CGFloat(strings - 1) * gap + 2 * gap }
    static var height: CGFloat { CGFloat(shown) * gap + 2 * gap }

    /// The fret the diagram starts at: the nut (1) while every finger is within four frets of it, else its lowest fret;
    /// the same rule as the legend's `baseFret` (chord-legend.ts), so the card and the legend draw one shape alike.
    static func baseFret(_ frets: [Int?]) -> Int {
        let fretted = frets.compactMap { $0 }.filter { $0 > 0 }
        guard let highest = fretted.max(), highest > shown, let lowest = fretted.min() else { return 1 }
        return lowest
    }

    /// What VoiceOver says for the diagram: each string from the 6th, not played, open or at its fret.
    static func words(_ frets: [Int?], _ text: UIText) -> String {
        frets.prefix(strings).enumerated().map { index, fret in
            let string = strings - index
            guard let fret else { return text.format("guitar.chordCard.muted", String(string)) }
            return FretboardFrame.words(GuitarViewAnswer.Position(string: string, fret: fret), text)
        }.joined(separator: "; ")
    }

    var body: some View {
        Canvas { context, _ in draw(in: &context) }
    }

    private func draw(in context: inout GraphicsContext) {
        let gap = Self.gap
        let left = gap
        let top = gap
        let base = Self.baseFret(frets)
        let ink = Color.ds("ink")
        let line = CGFloat.ds("stroke-icon")
        for fret in 0...Self.shown {
            let y = top + CGFloat(fret) * gap
            stroke(&context, CGPoint(x: left, y: y), CGPoint(x: left + CGFloat(Self.strings - 1) * gap, y: y), ink, fret == 0 && base == 1 ? line * 3 : line)
        }
        for string in 0..<Self.strings {
            let x = left + CGFloat(string) * gap
            stroke(&context, CGPoint(x: x, y: top), CGPoint(x: x, y: top + CGFloat(Self.shown) * gap), ink, line)
        }
        let radius = gap * 0.35
        for (string, fret) in frets.prefix(Self.strings).enumerated() {
            let x = left + CGFloat(string) * gap
            switch fret {
            case nil:
                label(&context, "×", at: CGPoint(x: x, y: top - gap / 2))
            case 0?:
                context.stroke(Path(ellipseIn: CGRect(x: x - radius * 0.7, y: top - gap / 2 - radius * 0.7, width: radius * 1.4, height: radius * 1.4)), with: .color(ink), lineWidth: line)
            case let fret?:
                let y = top + (CGFloat(fret - base) + 0.5) * gap
                context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)), with: .color(ink))
            }
        }
        if base > 1 {
            label(&context, String(base), at: CGPoint(x: left / 2 - CGFloat.ds("s-1"), y: top + gap / 2))
        }
    }

    private func stroke(_ context: inout GraphicsContext, _ from: CGPoint, _ to: CGPoint, _ colour: Color, _ width: CGFloat) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        context.stroke(path, with: .color(colour), lineWidth: width)
    }

    private func label(_ context: inout GraphicsContext, _ words: String, at point: CGPoint) {
        context.draw(Text(words).font(DSType.caption.token.font).foregroundStyle(Color.ds("ink-2")), at: point)
    }
}
