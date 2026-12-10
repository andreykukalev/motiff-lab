import SwiftUI

/// «Схема гармонии», the top of the map (v1.19 plan item 4): the chosen stretch's sentence, one line «ля минор · 3/8 · ♩ = 72»,
/// the form strip (a letter per section, as wide as its bars; a section split at its closes home as «A · 1», «A · 2»; the
/// stretch read unsure dashed, the one shown in cobalt; a tap chooses it), the scheme and the card of what is chosen on it
/// (side by side in landscape, one under the other upright), «По порядку» under the scheme, then «Сыграть раздел», its path
/// lit as it plays, with «Играть вместе». Every chord, step, move and word is music-core's (`dna` "harmonyMap").
extension DnaScreen {
    @ViewBuilder var scheme: some View {
        if let harmony = map.harmonyMap, let stretch = HarmonyScheme.stretch(harmony, chosen: stretchId) {
            let drawn = harmony.drawn(stretch)
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                if !stretch.lead.isEmpty {
                    Text(stretch.lead).dsType(.title).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: wordsWidth, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
                let memo = HarmonyScheme.memo(stretch, map, text)
                if !memo.heading.isEmpty {
                    Text(memo.heading).dsType(.body).foregroundStyle(Color.ds("ink-2")).accessibilityLabel(HarmonyScheme.headingSaid(memo, text))
                }
                if !map.form.isEmpty {
                    formStrip(harmony, shown: stretch)
                }
                if stretch.unclear {
                    unclearLine(stretch)
                } else {
                    caption(drawn.isDescent ? text["scheme.captionDescent"]
                            : HarmonyScheme.words(stretch, text, lettered: "scheme.caption", piece: "scheme.captionPiece",
                                                  text.count("scheme.chords", drawn.chords.count)))
                    schemeAndCard(stretch, drawn)
                }
                playRow(stretch)
            }
        }
    }

    /// The card beside the scheme: as wide as two of the lanes' name columns.
    private var cardWidth: CGFloat { 2 * nameWidth }

    @ViewBuilder private func schemeAndCard(_ stretch: HarmonyMap.Stretch, _ drawn: HarmonyMap.Stretch) -> some View {
        let choice = HarmonyScheme.choice(chosen, in: drawn)
        let litNow = lit(stretch, drawn)
        let picture = VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            HarmonySchemeView(stretch: drawn, choice: choice, lit: litNow, text: text) { hit in schemeTapped(hit, drawn) }
                .aspectRatio(5 / 3, contentMode: .fit)
            HarmonyOrderRow(order: stretch.order, stretch: drawn, chosen: HarmonyScheme.cells(choice, stretch, drawn: drawn, map),
                            sounding: litNow?.cell, text: text) { index in cellTapped(index, stretch) }
        }
        .padding(CGFloat.ds("s-4"))
        .background(Color.ds("paper"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
        let card = schemeCard(choice, stretch, drawn)
        if landscape {
            HStack(alignment: .top, spacing: CGFloat.ds("s-4")) {
                picture
                card.frame(width: cardWidth)
            }
        } else {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                picture
                card
            }
        }
    }

    /// The stretch is playing from «Сыграть раздел».
    private func stretchSounding(_ stretch: HarmonyMap.Stretch) -> Bool {
        DnaPlaying.card(stretch.range, heard: cardHeard, loop: player.loop, state: player.state)
    }

    private func lit(_ stretch: HarmonyMap.Stretch, _ drawn: HarmonyMap.Stretch) -> HarmonyScheme.Lit? {
        stretchSounding(stretch) ? HarmonyScheme.lit(stretch, drawn: drawn, map, tick: player.tick) : nil
    }

    // MARK: - The form strip

    private func formStrip(_ harmony: HarmonyMap, shown: HarmonyMap.Stretch) -> some View {
        let sections = HarmonyScheme.strip(map.form, harmony)
        let total = max(1, sections.reduce(0) { $0 + $1.bars })
        let gap = CGFloat.ds("s-1")
        return GeometryReader { proxy in
            let room = max(0, proxy.size.width - CGFloat(max(0, sections.count - 1)) * gap)
            HStack(spacing: gap) {
                ForEach(sections, id: \.section.id) { part in
                    stripSection(part, width: room * CGFloat(part.bars) / CGFloat(total), shown: shown)
                }
            }
        }
        .frame(height: CGFloat.ds("h-touch"))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["dna.form"])
    }

    /// A section of the strip `width` wide; one split at its closes home as «A · 1», «A · 2» under its letter, each part as
    /// wide as its bars (E-scheme-14).
    @ViewBuilder private func stripSection(_ part: HarmonyScheme.StripSection, width: CGFloat, shown: HarmonyMap.Stretch) -> some View {
        if part.parts.count > 1 {
            let inner = max(0, width - CGFloat(part.parts.count - 1) * SchemeStroke.seam)
            let shares = part.shares
            HStack(spacing: SchemeStroke.seam) {
                ForEach(Array(part.parts.enumerated()), id: \.element.id) { index, stretch in
                    stripButton(stretch.label, stretch, shown: shown).frame(width: inner * CGFloat(shares[index]))
                }
            }
            .frame(width: width)
        } else {
            stripButton(part.section.label, part.parts.first, shown: shown).frame(width: width)
        }
    }

    /// A section, or a part of one: its letter, cobalt while shown, dashed where its chords are read unsure; a section
    /// music-core gives no scheme for takes no tap.
    private func stripButton(_ label: String, _ stretch: HarmonyMap.Stretch?, shown: HarmonyMap.Stretch) -> some View {
        let on = stretch?.id == shown.id
        let shape = RoundedRectangle(cornerRadius: CGFloat.ds("r-s"))
        return Button {
            if let stretch { choose(stretch) }
        } label: {
            Text(label).dsType(.heading).lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.ds(on ? "accent-tint" : "surface"), in: shape)
                .overlay(shape.strokeBorder(Color.ds(on ? "accent" : "hairline-strong"),
                                            style: StrokeStyle(lineWidth: on ? 2 : 1, dash: on || !(stretch?.unclear ?? true) ? [] : SchemeStroke.dashed)))
        }
        .buttonStyle(.plain)
        .disabled(stretch == nil)
        .accessibilityLabel(text.format("scheme.section", label))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The stretch read unsure: the line that says so and the notes (plan default 5, E-scheme-4).
    private func unclearLine(_ stretch: HarmonyMap.Stretch) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            Text(text["scheme.unclear"]).dsType(.body).fixedSize(horizontal: false, vertical: true)
            Button(text["dna.inScore"]) { leave(stretch.range, insights: false) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
        .frame(maxWidth: wordsWidth, alignment: .leading)
    }

    // MARK: - Playing

    /// «Сыграть раздел», Stop while the stretch sounds; «Играть вместе» beside it where the hands can be told apart (as MAP-02),
    /// the map's one switch, which «Сыграть сразу» and «Сыграть самому» read too.
    private func playRow(_ stretch: HarmonyMap.Stretch) -> some View {
        let sounding = stretchSounding(stretch)
        return FlowLayout(spacing: CGFloat.ds("s-4"), alignment: .center) {
            Button {
                if sounding { stop() } else { playStretch(stretch) }
            } label: {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Icon(name: sounding ? "pause" : "play")
                    Text(text[sounding ? "dna.stop" : "scheme.play"])
                }
            }
            .buttonStyle(DSButtonStyle(kind: .primary))
            // An unclear stretch has no scheme and no «По порядку» to light (E-scheme-4).
            .accessibilityHint(text[stretch.unclear ? "scheme.playHintUnclear" : "scheme.playHint"])
            .accessibilityIdentifier("ml-scheme-play") // the walk's journey `harmony-scheme`: its label turns to «Стоп»
            if player.handsHeld.canSeparate {
                togetherSwitch
            }
        }
    }

    /// «Сыграть раздел»: the stretch once from its start, its path lit as it goes; with «Играть вместе» the right hand alone,
    /// the melody, for the player to play the chords, the hands back as they were when it stops (`handsGivenBack`, E-scheme-8).
    /// Changes the player's hands, loop and transport.
    private func playStretch(_ stretch: HarmonyMap.Stretch) {
        hearOnce(stretch.range)
        guard together, player.handsHeld.canSeparate, handsBack == nil else { return }
        let player = self.player, before = player.hands
        player.hands = .right
        handsBack = { player.hands = before }
    }

    // MARK: - Choosing

    private func choose(_ stretch: HarmonyMap.Stretch) {
        guard stretch.id != stretchId else { return }
        stretchId = stretch.id
        chosen = nil
        cardStep = 0
    }

    private func schemeTapped(_ hit: HarmonySchemeLayout.Hit, _ drawn: HarmonyMap.Stretch) {
        switch hit {
        case .node(let id):
            onChordTapped(id)
        case .step(let index):
            // A step that is no move's is no target of its own (E-scheme-3).
            guard let move = drawn.steps[index].move else { return }
            show(.move(move))
        case .bead(let index):
            show(.bead(index))
        }
    }

    /// A chord tapped on the scheme or in «По порядку»: the one way in (plan default 7), its card shown from its first form.
    func onChordTapped(_ id: String) {
        show(.chord(id))
    }

    /// Shows a choice's card from its first step or form (E-scheme-11): writes `chosen` and `cardStep`.
    private func show(_ choice: SchemeChoice) {
        chosen = choice
        cardStep = 0
    }

    /// A cell of «По порядку»: its chord's card; a bar with no chord, or read unsure, heard once (E-scheme-6).
    private func cellTapped(_ index: Int, _ stretch: HarmonyMap.Stretch) {
        let bar = stretch.order[index]
        if !bar.unsure, let chord = bar.chord {
            onChordTapped(chord)
        } else if let range = map.bar(bar.bar) {
            hearOnce(range)
        }
    }
}
