import SwiftUI

/// What the scheme's cards draw with the Reference's views, which Insights may not name (tools/quality/dependencies.mjs):
/// Workspace hands them in (`HarmonySchemeArt.swift`), as it hands Insights its trials. Nothing is drawn without them.
struct SchemeArt {
    /// A move's voicings engraved (`ReferenceNotation`), with its words for VoiceOver.
    var notes: (_ mei: String, _ label: String) -> AnyView
    /// A step of a move, or a chord, on the small keyboard (`MiniKeyboard` with its marks).
    var keys: (_ keys: HarmonyScheme.Keys) -> AnyView

    static var none: SchemeArt {
        SchemeArt(notes: { _, _ in AnyView(EmptyView()) }, keys: { _ in AnyView(EmptyView()) })
    }
}

/// The card beside the scheme (v1.19 plan item 5): a step tapped shows its move, its name with the chords and functions
/// small, its notes, the keys (plum where a note sounds, dashed where one left, a small arc to where it went), the words
/// about the hand, where else it is heard, «Послушать», «Сыграть самому», «В нотах»; a node tapped shows its chord, its
/// forms, its notes on the keys, «Послушать» where it is first heard. «Аккорды выведены из нот» under both.
extension DnaScreen {
    func schemeCard(_ choice: SchemeChoice?, _ stretch: HarmonyMap.Stretch, _ drawn: HarmonyMap.Stretch) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            switch choice {
            case .move(let id):
                if let move = drawn.move(id) { moveCard(move, stretch, drawn) }
            case .chord(let id):
                if let chord = drawn.chord(id) { chordCard(chord, stretch) }
            case .bead(let index):
                beadCard(index, stretch, drawn)
            case nil:
                EmptyView()
            }
            Tag(text: text["scheme.inferred"], kind: .assumed)
        }
        .padding(CGFloat.ds("s-4"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func moveCard(_ move: HarmonyMap.Move, _ stretch: HarmonyMap.Stretch, _ drawn: HarmonyMap.Stretch) -> some View {
        Text(text.format("scheme.moveOf", stretch.label)).overline()
        Text(move.name).dsType(.title).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        if !move.terms.isEmpty { caption(move.terms) }
        if !move.mei.isEmpty { art.notes(move.mei, move.name) }
        let symbols = move.chords.map { drawn.chord($0)?.symbol ?? "" }
        let step = min(moveStep, max(0, move.hand.count - 2))
        if move.hand.count > 2 { // a move of three chords or more: its steps one by one
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .center) {
                ForEach(0..<(move.hand.count - 1), id: \.self) { index in
                    Button(stepWords(symbols, index)) { moveStep = index }
                        .buttonStyle(DSChipStyle(on: index == step))
                }
            }
        }
        if let keys = HarmonyScheme.keys(of: move, step: step) {
            keyboard(keys, said: stepWords(symbols, step))
        }
        if !move.handWords.isEmpty {
            Text(move.handWords).dsType(.body).fixedSize(horizontal: false, vertical: true)
        }
        if !move.where.isEmpty { caption(move.where) }
        if let first = move.passages.first.map({ $0.onset..<$0.end }) {
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .center) {
                hearButton(first, worded: true)
                Button(text["scheme.playYourself"]) { // E-scheme-9: the held chords there, as «Сыграть сразу»
                    stop() // E-map-3: the map's sound first
                    playNow(DnaIntro.Entry(kind: .chords, chip: "v2.held", range: first), text.format("scheme.heldWay", move.name), together)
                }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                .accessibilityHint(text["map.playNowHint"])
                Button(text["dna.inScore"]) { leave(first, insights: false) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
        }
    }

    /// «Am → E», a step of a move by its chords' symbols.
    private func stepWords(_ symbols: [String], _ index: Int) -> String {
        symbols.indices.contains(index + 1) ? "\(symbols[index]) → \(symbols[index + 1])" : symbols.first ?? ""
    }

    @ViewBuilder private func chordCard(_ chord: HarmonyMap.Chord, _ stretch: HarmonyMap.Stretch) -> some View {
        Text(text.format("scheme.chordOf", stretch.label)).overline()
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            Text(chord.symbol).dsType(.title)
            Text(chord.name).dsType(.body).foregroundStyle(Color.ds("ink-2"))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        let function = chord.function == "none" ? "" : text["dna.fnName.\(chord.function)"]
        let terms = [chord.degree, function, chord.pull.map { text.format("scheme.pull", $0) } ?? ""].filter { !$0.isEmpty }
        if !terms.isEmpty { caption(terms.joined(separator: " · ")) }
        // E-scheme-11: the forms named, the one voicing music-core gives on the keys.
        if chord.variants.count > 1 { caption(text.format("scheme.variants", chord.variants.joined(separator: ", "))) }
        if let keys = HarmonyScheme.keys(from: nil, to: chord.voicing) {
            keyboard(keys, said: chord.symbol)
        }
        caption(text.format("scheme.chordBars", text.count("dna.bars", chord.bars), stretch.label))
        let first = chord.first.onset..<chord.first.end
        FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .center) {
            hearButton(first, worded: true)
            Button(text["dna.inScore"]) { leave(first, insights: false) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
    }

    /// A bead of a descent: its chord's card where music-core is sure of it, else that it is read unsure, heard where struck.
    @ViewBuilder private func beadCard(_ index: Int, _ stretch: HarmonyMap.Stretch, _ drawn: HarmonyMap.Stretch) -> some View {
        if drawn.beads.indices.contains(index) {
            let bead = drawn.beads[index]
            if !bead.unsure, let chord = drawn.chord(bead.chord) {
                chordCard(chord, stretch)
            } else {
                Text(text.format("scheme.chordOf", stretch.label)).overline()
                Text(bead.symbol.flatMap { bead.unsure ? nil : $0 } ?? text["scheme.unsureChord"]).dsType(.heading)
                if let cell = HarmonyScheme.sounding(stretch.order, map, tick: bead.at), let range = map.bar(stretch.order[cell].bar) {
                    hearButton(range, worded: true)
                }
            }
        }
    }

    /// The keys handed in by Workspace, read out by the chords they show, with what the plum marks mean under them.
    @ViewBuilder private func keyboard(_ keys: HarmonyScheme.Keys, said: String) -> some View {
        art.keys(keys)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text.format("scheme.keys", said))
        HStack(spacing: CGFloat.ds("s-3")) {
            legend(dashed: false, text["scheme.sounding"])
            if !keys.left.isEmpty { legend(dashed: true, text["scheme.left"]) }
        }
        .accessibilityHidden(true)
    }

    private func legend(dashed: Bool, _ words: String) -> some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            Circle()
                .strokeBorder(Color.ds("plum"), style: StrokeStyle(lineWidth: dashed ? 1.5 : 0, dash: [2, 2]))
                .background(Circle().fill(dashed ? Color.clear : Color.ds("plum")))
                .frame(width: CGFloat.ds("s-3"), height: CGFloat.ds("s-3"))
            Text(words).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
    }
}
