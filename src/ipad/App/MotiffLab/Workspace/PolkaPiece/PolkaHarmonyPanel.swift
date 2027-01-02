import SwiftUI

/// «Гармония и строение» of the chosen place (brief 4.6.6, 4.7.17; canvas B-03, O-05): its key, where its harmony goes, the places with the notes of a
/// chord the musician said, and where its music is heard again. What the app reads says «Похоже» on a dashed stripe; what the musician
/// said of a chord is counted as said. Every chord leads to its sheet (PolkaOwnChordPanel). PolkaHarmony owns it all.
struct PolkaHarmonyPanel: View {
    let session: PolkaPieceSession
    let layout: PolkaPiecePanelLayout
    @ObservedObject var selection: SelectionModel
    @ObservedObject var harmony: PolkaHarmony
    @ObservedObject var standing: PolkaStandingTries
    let place: PolkaPanelPlace?
    /// Opens the sheet of a bar's chord in the panel's place.
    let correct: (Int) -> Void
    let close: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.harmony"], icon: .note, place: place, row: EmptyView(), text: text, close: close,
                            left: PolkaPieceAssistant(session).clearShown) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) { content }
        } footer: {
            EmptyView()
        }
        // A container of its own, else its id takes the place of the panel's (as PolkaToolsPanel).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-harmony")
    }

    @ViewBuilder private var content: some View {
        if let chosen = selection.selection {
            if let tried = standing.over(chosen.onset..<chosen.end) {
                PolkaTryStandsLine(standing: standing, one: tried, text: text)
            } else if let read = harmony.read {
                if !read.keys.isEmpty { PolkaKeyCard(session: session, keys: read.keys, others: read.otherKeys, sound: session.tools.answersSound) }
                PolkaHarmonyGoesCard(session: session, read: read, chords: session.tools.chords, correct: correct)
                ForEach(read.same) { PolkaSameNotesCard(same: $0, text: text) { harmony.chord.put($0, at: $1) } }
                if let returns = read.returns {
                    PolkaStripeCard(ground: .assumed) { PolkaPlaceAnswer(session: session, title: text["polkaPiece.harmony.returns"], id: "harmonyReturns", answer: returns) }
                }
            } else {
                HStack(spacing: PolkaMeasure.lackingGap) {
                    PolkaIcon(.clock, size: PolkaMeasure.lackingSign).accessibilityHidden(true)
                    Text(text["polkaPiece.structure.counting"]).polkaText(PolkaType.lacking)
                }
                .foregroundStyle(PolkaColor.textMuted)
            }
        } else {
            PolkaNoPlaceLine(session: session)
        }
    }
}

/// «Тональность»: the key of the place, and its scale to hear; each where it changes on the way.
private struct PolkaKeyCard: View {
    /// Observed for the sound that may not be ready yet.
    @ObservedObject var session: PolkaPieceSession
    let keys: [PlaceKeyAnswer.Key]
    let others: [StructureAnswer.NamedKey]
    @ObservedObject var sound: PolkaHeardAlone<String>
    /// The key whose chip has the others open.
    @State private var naming: Double?

    private var text: UIText { session.text }
    /// The notes or the musician name it; else it is the app's guess.
    private var ground: PolkaGround { keys.contains { $0.state == .guess } ? .assumed : .determined }

    var body: some View {
        PolkaStripeCard(ground: ground) {
            VStack(alignment: .leading, spacing: 0) {
                PolkaCardTitle(title: text["polkaPiece.structure.key"], ground: ground).padding([.horizontal, .top], PolkaSpace.lg)
                ForEach(keys, id: \.onset) { key in
                    VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                        if keys.count > 1 {
                            Text(key.address).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).accessibilityLabel(key.addressSpoken)
                        }
                        Text(key.text).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
                        if key.state == .own { theirs(key) }
                    }
                    .padding(.horizontal, PolkaSpace.lg)
                    .padding(.vertical, PolkaSpace.sm)
                    scale(key)
                }
            }
        }
    }

    /// «Ваша тональность»: a touch changes it.
    private func theirs(_ key: PlaceKeyAnswer.Key) -> some View {
        PolkaOwnChip(title: text["polkaPiece.structure.key.own"]) { naming = key.onset }
            .disabled(others.isEmpty)
            .accessibilityHint(others.isEmpty ? "" : text["polkaPiece.structure.key.change"])
            .polkaPopover(isPresented: Binding { naming == key.onset } set: { if !$0 { naming = nil } }) {
                PolkaKeyChoice(keys: others) { other in
                    naming = nil
                    session.offers.structure.name(other)
                }
            }
    }

    private func scale(_ key: PlaceKeyAnswer.Key) -> some View {
        let id = "harmonyScale \(key.onset)", sounds = sound.sounding == id
        return VStack(spacing: 0) {
            PolkaRule()
            PolkaAssistantActionButton(title: text["polkaPiece.harmony.scale"], icon: sounds ? .pause : .play, dark: true) {
                PolkaReferenceHeard(session: session).press(id, ["fifths": key.fifths, "mode": key.mode, "id": key.mode == "minor" ? "scale.naturalMinor" : "scale.major"], at: key.onset)
            }
            .padding(.horizontal, PolkaSpace.md)
            .polkaUnavailable(session.soundWaits)
            .accessibilityValue(sounds ? text["polkaPiece.assistant.sounds"] : "")
        }
    }
}

/// «Куда идёт гармония»: the app's reading with the musician's own chords counted in, or what it lacks; what it rests on, where else the
/// same is heard, and the way to correct a chord.
private struct PolkaHarmonyGoesCard: View {
    let session: PolkaPieceSession
    let read: PolkaHarmony.Read
    @ObservedObject var chords: PolkaChordRound
    let correct: (Int) -> Void
    @State private var based = false
    @State private var again = false

    private var text: UIText { session.text }
    private var own: [ChordRoundAnswer.Bar] { chords.bars.filter { $0.own && $0.bar > 0 } }

    var body: some View {
        PolkaStripeCard(ground: read.goes == nil ? .missing : .assumed) {
            VStack(alignment: .leading, spacing: 0) {
                if let goes = read.goes {
                    PolkaPlaceAnswer(session: session, title: text["polkaPiece.harmony.goes"], id: "harmonyGoes", answer: goes)
                } else {
                    unknown
                }
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    if !own.isEmpty { said }
                    if read.goes != nil, session.player.sound.semitones != 0 {
                        Text(text["polkaPiece.harmony.written"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                    }
                    if read.goes != nil {
                        PolkaFoldedWords(title: text["polkaPiece.harmony.based"], words: text["polkaPiece.harmony.based.words"], open: $based, text: text)
                    }
                }
                .padding(.horizontal, PolkaSpace.lg)
                if read.goes != nil, let elsewhere = read.again { same(elsewhere) }
                PolkaRule()
                PolkaCorrectChord(chords: chords, title: text[read.goes == nil ? "polkaPiece.harmony.nameOwn" : "polkaPiece.harmony.correct"], text: text, correct: correct)
                    .padding(.horizontal, PolkaSpace.md)
            }
        }
    }

    /// Too few chords have a name to say where they go.
    private var unknown: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaCardTitle(title: text["polkaPiece.harmony.goes"], ground: .missing)
            PolkaMissingLine(words: text["polkaPiece.harmony.unknown"])
        }
        .padding(PolkaSpace.lg)
    }

    /// «В 13. стоит ваш E, ход посчитан с ним.»: each leads to its sheet.
    private var said: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text.format("polkaPiece.harmony.withOwn", text.listed(own.map { "\(BarSpan($0.bar, $0.bar).text) \($0.symbol)" })))
                .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(text.format("polkaPiece.harmony.withOwn", text.listed(own.map { "\(barsText($0.bar, $0.bar, text)) \(PolkaChordRound.spoken($0, text))" })))
            PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: 0) {
                ForEach(own) { bar in
                    PolkaOwnChip(title: text.format("polkaPiece.harmony.own", BarSpan(bar.bar, bar.bar).text)) { correct(bar.bar) }
                        .accessibilityLabel(text.format("polkaPiece.harmony.own.spoken", barsText(bar.bar, bar.bar, text)))
                }
            }
        }
    }

    /// «Где ещё этот ход», answered under its row.
    @ViewBuilder private func same(_ elsewhere: AssistantAnswer) -> some View {
        PolkaRule()
        PolkaAssistantActionButton(title: text["polkaPiece.harmony.again"], icon: .search) { again.toggle() }
            .padding(.horizontal, PolkaSpace.md)
            .accessibilityValue(text[again ? "polkaPiece.structure.counted.open" : "polkaPiece.structure.counted.closed"])
        if again { PolkaPlaceAnswer(session: session, title: nil, id: "harmonyAgain", answer: elsewhere) }
    }
}

/// One of the app's ready answers about a place, in a card of the panel: its title, its point, what is under it and what lets hear it.
private struct PolkaPlaceAnswer: View {
    let session: PolkaPieceSession
    let title: String?
    /// Names what sounds of it.
    let id: String
    let answer: AssistantAnswer
    /// From a window back to the notes.
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        let words = PolkaAnswerWords(answer: answer, text: session.text)
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            if let title { PolkaCardTitle(title: title, ground: .assumed) }
            PolkaAnswerText(words: words, inlines: answer.lead, style: PolkaType.lead, show: show)
            PolkaAnswerBlocks(session: session, id: id, words: words, blocks: answer.more, show: show)
            ForEach(Array((answer.actions ?? []).enumerated()), id: \.offset) { index, action in
                // Its other questions have rows of their own here.
                PolkaAnswerActionRow(session: session, sound: session.tools.answersSound, id: "\(id).\(index)", action: action, compared: [], ask: nil)
            }
        }
        .padding(PolkaSpace.lg)
    }

    private func show(_ place: BarSpan) {
        PolkaPieceAssistant(session).show(place)
        leave?()
    }
}

/// «Те же ноты, E и B»: the other places with the notes of a chord the musician said, each with the chord that stands there and the button that sets theirs.
private struct PolkaSameNotesCard: View {
    let same: PolkaHarmony.SameNotes
    let text: UIText
    /// Sets the chord at a place.
    let put: (ChordChoice, Range<Double>) -> Void

    var body: some View {
        PolkaStripeCard(ground: .determined) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaCardTitle(title: text.format("polkaPiece.harmony.same", text.listed(same.sheet.notes.map(\.name))), ground: .determined)
                    Text(text.count("polkaPiece.harmony.samePlaces", same.sheet.same.count)).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink)
                }
                .padding(PolkaSpace.lg)
                ForEach(same.sheet.same, id: \.onset, content: row)
            }
        }
    }

    private func row(_ other: OwnChordAnswer.Same) -> some View {
        let symbol = same.own.symbol
        return VStack(spacing: 0) {
            PolkaRule()
            HStack(spacing: PolkaSpace.md) {
                Text(other.address).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityLabel(other.addressSpoken)
                Spacer(minLength: 0)
                Text(other.own ?? other.app ?? text["polkaPiece.chords.unnamed"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                Button { put(same.own.chord, other.ticks) } label: { Text(text.format("polkaDraft.chord.put", symbol)).fixedSize() }
                    .buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityLabel(text.format("polkaPiece.harmony.put.spoken", symbol, other.addressSpoken))
            }
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.xs)
        }
    }
}
