import SwiftUI

/// «Изменить пробу» (canvas B-30) and its «Ритм пробы» (B-46): one pattern of the accompaniment, and what adds to it. Every touch changes the try at
/// once; there is nothing to apply. What the notes cannot take is off and says why. Of a row that is no try of this build the change makes
/// a new one, which the row under the header says.
struct PolkaTryChangePanel: View {
    let layout: PolkaPiecePanelLayout
    @ObservedObject var tries: PolkaDraftTries
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    @Binding var panel: PolkaDraftScreen.Panel?
    /// «Править ноты руками».
    let byHand: () -> Void

    private var inRhythm: Bool { panel == .rhythm }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text[inRhythm ? "polkaDraft.rhythm" : "polkaDraft.change"], icon: inRhythm ? .rhythm : .swap, place: place,
                            text: text, close: { panel = nil }) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let offers = tries.offers?.offers {
                    if inRhythm {
                        PolkaTryRhythms(tries: tries, offers: offers, text: text)
                    } else {
                        PolkaTryChanges(tries: tries, offers: offers, text: text, byHand: byHand) { show(.rhythm) }
                    }
                } else if let reason = tries.offers?.reason {
                    PolkaMissingLine(words: reason)
                }
            }
        }
        .environment(\.polkaPanelBack, inRhythm ? PolkaPanelBack(title: text["polkaDraft.change.all"], spoken: text["polkaDraft.change.back"]) { show(.change) } : nil)
        .task(id: draft.row) { await tries.read() }
    }

    private func show(_ wanted: PolkaDraftScreen.Panel) {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        panel = wanted
    }

    /// «меняется Проба 1 1–8».
    private var place: PolkaPanelPlace? {
        draft.row.map { row in
            PolkaPanelPlace(name: row.title, handwritten: row.own, bars: draft.bars?.text ?? "", before: text[row.changeable ? "polkaDraft.changes" : "polkaDraft.changes.new"],
                            barsSpoken: draft.bars?.words(text))
        }
    }
}

/// B-30: the pattern, one of five, and what adds to it.
private struct PolkaTryChanges: View {
    let tries: PolkaDraftTries
    let offers: DraftTryOffersAnswer.Offers
    let text: UIText
    let byHand: () -> Void
    let openRhythm: () -> Void

    var body: some View {
        PolkaPanelHeading(title: text["polkaDraft.pattern"])
        PolkaTryCard(items: offers.patterns, id: \.change) { pattern in
            PolkaTryChoice(title: text["polkaDraft.pattern.\(pattern.change)"], chosen: pattern.chosen, reason: pattern.reason) { tries.pattern(pattern.change) }
                .accessibilityIdentifier("ml-try-\(pattern.change)")
        }
        PolkaPanelHeading(title: text["polkaDraft.adds"])
        PolkaTryCard(items: Adds.allCases, id: \.self) { adds in
            row(adds).padding(.horizontal, PolkaSpace.md).padding(.vertical, PolkaSpace.xxs)
        }
        PolkaTryCard(items: [0], id: \.self) { _ in
            let why = offers.rhythmOnly.on ? text["polkaDraft.notes.rhythmOnly"] : nil
            Button(action: byHand) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(.keyboard, size: PolkaMeasure.iconMedium)
                    PolkaTitleAndDetail(title: text["polkaDraft.notes"], detail: why, enabled: why == nil)
                    Spacer(minLength: 0)
                    PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                }
                .foregroundStyle(why == nil ? PolkaColor.ink : PolkaColor.nodata)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .polkaUnavailable(why)
            .accessibilityIdentifier("ml-try-notes-open")
        }
    }

    private enum Adds: CaseIterable { case rhythm, octave, key, ornaments }

    @ViewBuilder private func row(_ adds: Adds) -> some View {
        switch adds {
        case .rhythm:
            Button(action: openRhythm) {
                words(.icon(.rhythm), "polkaDraft.adds.rhythm") {
                    HStack(spacing: PolkaSpace.sm) {
                        Text(rhythm).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).multilineTextAlignment(.trailing)
                        PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                    }
                }
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(text["polkaDraft.adds.rhythm"])
            .accessibilityValue(rhythm)
            .accessibilityAction { openRhythm() }
            .accessibilityIdentifier("ml-try-rhythm")
        case .octave:
            words(.icon(.updown), "polkaDraft.adds.octave") {
                stepper("polkaDraft.adds.octave", offers.octave, value: RecordingWorkAnswer.Sound.signed(offers.octave.by), move: tries.octave(up:))
            }
        case .key:
            words(.icon(.transp), "polkaDraft.adds.key") {
                stepper("polkaDraft.adds.key", offers.semitones, value: offers.semitones.key ?? RecordingWorkAnswer.Sound.signed(offers.semitones.by), move: tries.semitone(up:))
            }
        case .ornaments:
            HStack(spacing: PolkaSpace.md) {
                PolkaSign(.ornaments, size: CGSize(width: PolkaMeasure.iconMedium, height: PolkaMeasure.iconMedium)).accessibilityHidden(true)
                PolkaToggle(title: text["polkaDraft.adds.ornaments"], detail: offers.ornaments.reason, isOn: Binding { offers.ornaments.on } set: { tries.ornaments($0) },
                            unavailable: offers.ornaments.reason)
            }
        }
    }

    /// «как написан», «пунктир, только ритм».
    private var rhythm: String {
        let chosen = offers.rhythms.first(where: \.chosen)?.change ?? "asWritten"
        let meter = chosen == "otherMeter" ? offers.meter.map { $0.map(String.init).joined(separator: "/") } : nil
        return [meter ?? text["polkaDraft.rhythm.\(chosen).now"], offers.rhythmOnly.on ? text["polkaDraft.rhythm.only.now"] : nil].compactMap { $0 }.joined(separator: ", ")
    }

    /// A sign and a name, and at the row's end what it stands at, or under the name where there is no room.
    private func words(_ sign: PolkaMoreItem.Sign, _ name: String, @ViewBuilder value: () -> some View) -> some View {
        let name = HStack(spacing: PolkaSpace.md) {
            sign.drawn(PolkaMeasure.iconMedium)
            Text(text[name]).polkaText(PolkaType.label).fixedSize()
        }
        .foregroundStyle(PolkaColor.ink)
        .accessibilityHidden(true)
        let value = value()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                name
                Spacer(minLength: 0)
                value
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                name
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: PolkaSize.control)
    }

    private func stepper(_ name: String, _ moved: DraftTryOffersAnswer.Moved, value: String, move: @escaping (Bool) -> Void) -> some View {
        let name = text[name]
        return PolkaTempo(value: value, caption: nil, name: name, slower: PolkaAction(title: text.format("polkaDraft.adds.lower", name)) { move(false) },
                          faster: PolkaAction(title: text.format("polkaDraft.adds.higher", name)) { move(true) }, canSlow: moved.down, canSpeed: moved.up, look: .card)
    }
}

/// B-46: the rhythm changed by one touch, what the change did to the notes under the one chosen, and «Только ритм».
private struct PolkaTryRhythms: View {
    let tries: PolkaDraftTries
    let offers: DraftTryOffersAnswer.Offers
    let text: UIText

    var body: some View {
        PolkaPanelHeading(title: text["polkaDraft.rhythm.heading"])
        PolkaTryCard(items: offers.rhythms, id: \.change) { rhythm in
            let meters = rhythm.change == "otherMeter" && rhythm.chosen
            VStack(alignment: .leading, spacing: 0) {
                PolkaTryChoice(title: text["polkaDraft.rhythm.\(rhythm.change)"], chosen: rhythm.chosen, reason: rhythm.reason, at: at(rhythm),
                               told: rhythm.chosen ? offers.explanation : nil) {
                    tries.rhythm(rhythm.change, meter: rhythm.change == "otherMeter" ? offers.meter ?? offers.meters.first : nil)
                }
                .accessibilityIdentifier("ml-try-\(rhythm.change)")
                if meters, offers.meters.count > 1 {
                    PolkaPresets(name: text["polkaDraft.rhythm.otherMeter"], options: offers.meters.map { PolkaOption(value: $0, title: $0.map(String.init).joined(separator: "/")) },
                                 selection: Binding { offers.meter ?? [] } set: { tries.rhythm("otherMeter", meter: $0) })
                        .padding(.leading, PolkaChoiceRow.wordsInset)
                        .padding([.trailing, .bottom], PolkaSpace.md)
                }
            }
            .background(meters ? PolkaColor.appBg : Color.clear)
        }
        // One row, the same one on and off.
        PolkaTryCard(items: [0], id: \.self) { _ in
            let only = offers.rhythmOnly
            Button(action: tries.rhythmOnly) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(.rhythm)
                        .foregroundStyle(only.reason != nil ? PolkaColor.nodata : only.on ? PolkaColor.app : PolkaColor.ink)
                        .frame(width: PolkaToolMeasure.draftTile, height: PolkaToolMeasure.draftTile)
                        .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    PolkaTitleAndDetail(title: text["polkaDraft.rhythm.only"], detail: only.reason ?? text[only.on ? "polkaDraft.rhythm.only.off" : "polkaDraft.rhythm.only.line"],
                                        enabled: only.reason == nil)
                    Spacer(minLength: 0)
                    PolkaIcon(only.on ? .check : .right, size: PolkaMeasure.iconSmall)
                }
                .foregroundStyle(only.reason == nil ? PolkaColor.ink : PolkaColor.nodata)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .background(only.on ? PolkaColor.appBg : Color.clear)
            .polkaUnavailable(only.reason)
            .polkaSelected(only.on)
            .accessibilityIdentifier("ml-try-rhythm-only")
        }
    }

    /// «на восьмую», «станет 1–16».
    private func at(_ rhythm: DraftTryOffersAnswer.Change) -> String? {
        switch rhythm.change {
        case "earlier", "later", "swing", "straight", "otherMeter": text["polkaDraft.rhythm.\(rhythm.change).at"]
        case "longer", "shorter": rhythm.bars.flatMap { bars in
            bars.count == 2 ? text.format("polkaDraft.rhythm.becomes", BarSpan(bars[0], bars[1]).text) : nil
        }
        default: nil
        }
    }
}

/// Rows in one card, one under another, a rule between.
struct PolkaTryCard<Item, ID: Hashable, Row: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items, id: id) { item in
                if item[keyPath: id] != items.first?[keyPath: id] { PolkaRule() }
                row(item)
            }
        }
        .polkaRaised()
    }
}

/// One change of several: its circle, its name, in a word what it does at the row's end, and under the one chosen what it did. What the notes
/// cannot take is pale, with why under its name.
struct PolkaTryChoice: View {
    let title: String
    let chosen: Bool
    let reason: String?
    var at: String?
    var told: String?
    let action: () -> Void

    var body: some View {
        Button { if !chosen { action() } } label: {
            HStack(spacing: PolkaSpace.md) {
                PolkaChoiceMark(chosen: chosen, enabled: off == nil, colour: PolkaColor.app)
                PolkaTitleAndDetail(title: title, detail: off ?? told, enabled: off == nil)
                Spacer(minLength: 0)
                if off == nil, told == nil, let at { Text(at).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).multilineTextAlignment(.trailing) }
            }
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .background(chosen ? PolkaColor.appBg : Color.clear)
        .polkaUnavailable(off)
        .polkaSelected(chosen)
    }

    /// One chosen can always be read, whatever was changed after it.
    private var off: String? { chosen ? nil : reason }
}
