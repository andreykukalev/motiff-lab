import SwiftUI

/// The answer's words with its links drawn: each link in the accent with a dotted underline, the one whose card is open on
/// a tint; a citation with nothing to open in the secondary ink, so blue always means a tap does something.
extension AnswerText {
    static func attributed(_ pieces: [AnswerPiece], opened: Int?) -> AttributedString {
        pieces.enumerated().reduce(into: AttributedString()) { words, item in
            let (index, piece) = item
            var part = AttributedString(piece.shown)
            if piece.link != nil {
                part.link = URL(string: "\(scheme):\(index)")
                part.underlineStyle = Text.LineStyle(pattern: .dot)
                if index == opened { part.backgroundColor = Color.ds("accent-tint") }
            } else if piece.cites != nil {
                part.foregroundColor = Color.ds("ink-2")
            }
            words += part
        }
    }

    /// The answer cut where an open link's card goes: right after the sentence or line that holds the link, so the card
    /// opens at the word (Andrei's answer 1), the rest of the answer under it; whole when no card is open or the
    /// sentence ends the answer.
    static func split(_ pieces: [AnswerPiece], opened: Int?) -> (head: AttributedString, tail: AttributedString?) {
        let whole = attributed(pieces, opened: opened)
        guard let opened, pieces.indices.contains(opened) else { return (whole, nil) }
        let characters = Array(whole.characters)
        let after = min(pieces[...opened].reduce(0) { $0 + $1.shown.count }, characters.count)
        guard let cut = sentenceEnd(characters, from: after) else { return (whole, nil) }
        var rest = cut
        while rest < characters.count, characters[rest].isWhitespace { rest += 1 }
        guard rest < characters.count else { return (whole, nil) }
        let view = whole.characters
        return (AttributedString(whole[view.startIndex..<view.index(view.startIndex, offsetBy: cut)]),
                AttributedString(whole[view.index(view.startIndex, offsetBy: rest)...]))
    }

    /// Where the sentence going on at `from` ends: before a line break, or after its . ! ? or … when a space or the end
    /// follows (so "1.5" goes on); nil when the answer ends first.
    private static func sentenceEnd(_ characters: [Character], from: Int) -> Int? {
        var index = from
        while index < characters.count {
            let character = characters[index]
            if character.isNewline { return index }
            if ".!?…".contains(character), index + 1 == characters.count || characters[index + 1].isWhitespace { return index + 1 }
            index += 1
        }
        return nil
    }
}

/// The card a link opens, right after the word's sentence (Andrei's answer 1: a card at the word, not a jump away): a chord's own card
/// with its sound, a key, a term's line, a place's line; with the ways on that the screen behind can take, none where it
/// takes none (`act` nil, in a draft).
struct AnswerLinkCard: View {
    let link: AnswerLink
    let bars: ClosedRange<Int>?
    let text: UIText
    let act: ((AnswerAction) -> Void)?
    let close: () -> Void
    @Environment(\.chordCard) private var chordCard

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(alignment: .firstTextBaseline) {
                Text(heading).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
                Spacer(minLength: 0)
                Button(action: close) {
                    Icon(name: "close", size: CGFloat.ds("icon-s")).frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(text["answer.closeCard"])
            }
            if link.kind == .chord, let chord = link.chord, let card = chordCard.card {
                card(ChordCardRequest(step: chord.step, alter: chord.alter, type: chord.type, role: chord.role))
            } else if let line = link.line {
                Text(line).dsType(.body).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
            }
            if let doubt = link.doubt {
                Text(doubt).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
            if let act, !ways.isEmpty {
                FlowLayout(spacing: CGFloat.ds("s-2")) {
                    ForEach(Array(ways.enumerated()), id: \.offset) { _, way in
                        Button(way.label) { act(way.action) }
                            .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    }
                }
            }
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("accent-tint-strong")))
        .accessibilityElement(children: .contain)
    }

    private var heading: String {
        let words = link.heading ?? link.title
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// The ways on from the card: the place's bars selected or heard, the chord or key in the Reference, where a term leads.
    var ways: [(label: String, action: AnswerAction)] {
        var ways: [(label: String, action: AnswerAction)] = []
        if let bars, link.kind != .key, link.kind != .term {
            ways.append((text.format("answer.select", barsText(bars.lowerBound, bars.upperBound, text)), .select(bars)))
            ways.append((text["answer.listen"], .listen(bars)))
        }
        switch link.kind {
        case .chord:
            if let chord = link.chord { ways.append((text["answer.inReference"], .reference(.chord(step: chord.step, alter: chord.alter, type: chord.type)))) }
        case .key:
            if let key = link.key { ways.append((text["answer.circle"], .reference(.key(fifths: key.fifths, minor: key.minor)))) }
        case .term:
            if let way = Self.way(opens: link.opens, target: link.target, text: text) { ways.append(way) }
        case .place:
            break
        }
        return ways
    }

    /// Where a term leads: the Reference's keys on the piece's key, a chord's or a scale's card, the explorer, the map.
    static func way(opens: String?, target: String?, text: UIText) -> (label: String, action: AnswerAction)? {
        switch (opens, target) {
        case ("keys", _): (text["answer.circle"], .reference(.keys))
        case let ("chord", type?): (text["answer.inReference"], .reference(.chordType(type)))
        case let ("scale", form?): (text["answer.inReference"], .reference(.scale(form)))
        case let ("explorer", texture?): (text["answer.inExplorer"], .reference(.explorer(texture)))
        case ("map", _): (text["answer.map"], .map)
        default: nil
        }
    }
}

/// The row under an answer (0018 «Answers that act»; the Assistant links): the model's practice actions, the engine's
/// actions, then the questions to ask next, each a chip; nothing where there is none.
struct AnswerActionsRow: View {
    let exchange: AssistantExchange
    let text: UIText
    /// The screen behind takes the practice and the engine's actions; in a draft only the questions are offered.
    let acts: Bool
    let act: (AnswerAction) -> Void

    var body: some View {
        let offers = acts ? exchange.practice ?? [] : []
        let actions = acts ? (exchange.actions ?? []).filter { $0.action != nil } : []
        let asks = exchange.asks ?? []
        if !offers.isEmpty || !actions.isEmpty || !asks.isEmpty {
            FlowLayout(spacing: CGFloat.ds("s-2")) {
                ForEach(Array(offers.enumerated()), id: \.offset) { _, offer in
                    AssistantPracticeChip(offer: offer) { act(.practise(offer)) }
                }
                ForEach(Array(actions.enumerated()), id: \.offset) { _, offer in
                    Button {
                        if let action = offer.action { act(action) }
                    } label: {
                        HStack(spacing: CGFloat.ds("s-1")) {
                            Icon(name: Self.icon(offer.kind), size: CGFloat.ds("icon-s"))
                            Text(offer.label).lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    .buttonStyle(DSChipStyle())
                }
                ForEach(asks, id: \.self) { question in
                    Button(question) { act(.ask(question)) }
                        .buttonStyle(DSChipStyle())
                        .accessibilityHint(text["answer.askHint"])
                }
            }
        }
    }

    private static func icon(_ kind: String) -> String {
        switch kind {
        case "listen": "play"
        case "circle": "keysig"
        default: "dna"
        }
    }
}
