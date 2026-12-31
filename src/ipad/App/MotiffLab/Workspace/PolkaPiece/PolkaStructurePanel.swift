import SwiftUI

/// «Как устроена» of the whole piece (canvas VP-01…VP-04, VP-17, O-06; brief 4.7.1, 4.7.8): what the notes state, how much of them is new and what comes
/// again, by the musician's sections where they have marked any, and the ways on: marking them, the app's version, «Сыграть сразу».
/// What is not known is said in its place. PolkaStructure owns it all.
struct PolkaStructurePanel: View {
    let session: PolkaPieceSession
    let layout: PolkaPiecePanelLayout
    @Binding var panel: PolkaPieceScreen.Panel?
    @ObservedObject var structure: PolkaStructure
    @ObservedObject var standing: PolkaStandingTries
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.structure"], icon: .whole, text: text, close: { panel = nil }) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let answer = structure.answer { PolkaPrintedCard(printed: answer.printed, look: look, name: structure.name, text: text) }
                news
                // It all is of what is written, not of a try heard in its place.
                if structure.count?.novelty != nil, !standing.tries.isEmpty {
                    Text(text["polkaPiece.structure.tries"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                }
                if structure.answer != nil {
                    if structure.own.sections.isEmpty { PolkaMissingLine(words: text["polkaPiece.sections.none"]) }
                    PolkaSectionWays(session: session, panel: $panel, place: .panel)
                }
                PolkaMoreItem(title: text["polkaPiece.playNow"], sign: .icon(.keys), close: {}, action: { panel = .playNow })
                    .accessibilityIdentifier("ml-play-now")
            }
        }
    }

    /// The bar is shown in the notes, which come out from under a window.
    private func look(_ tick: Double) {
        leave?()
        structure.looked.send(tick)
    }

    /// The new and what comes again, or that it is still counted, or what it waits for.
    @ViewBuilder private var news: some View {
        if let novelty = structure.count?.novelty {
            PolkaNoveltyCard(novelty: novelty, structure: structure, alone: structure.alone, session: session, look: look)
        } else {
            PolkaStripeCard(ground: .missing) {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    Text(text["polkaPiece.structure.news"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).accessibilityAddTraits(.isHeader)
                    if let doubt = structure.answer?.unchecked {
                        PolkaMissingLine(words: text["polkaPiece.structure.unchecked"], action: PolkaAction(title: text["polkaPiece.structure.check"]) {
                            session.tools.acts.beside?.leave(at: doubt.ticks, in: session)
                        }, hint: text["polkaPiece.structure.check.hint"])
                    } else {
                        HStack(spacing: PolkaMeasure.lackingGap) {
                            PolkaIcon(.clock, size: PolkaMeasure.lackingSign).accessibilityHidden(true)
                            Text(text["polkaPiece.structure.counting"]).polkaText(PolkaType.lacking)
                        }
                        .foregroundStyle(PolkaColor.textMuted)
                    }
                }
                .padding(PolkaSpace.lg)
            }
        }
    }
}

/// «В нотах»: the key, the meter and the tempo the notes state, or where they change, each change a way to its bar. A key they do not state is the
/// app's guess until the musician names one, which is then their own.
private struct PolkaPrintedCard: View {
    let printed: StructureAnswer.Printed
    /// Shows the bar at a tick in the notes.
    let look: (Double) -> Void
    /// The musician names the key.
    let name: (StructureAnswer.NamedKey) -> Void
    let text: UIText
    @State private var naming = false

    var body: some View {
        PolkaStripeCard(ground: .determined) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaCardTitle(title: text["polkaPiece.structure.printed"], ground: .determined).padding([.horizontal, .top], PolkaSpace.lg)
                if printed.changes.isEmpty {
                    VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                        PolkaFlow(spacing: PolkaSpace.xl, lineSpacing: PolkaSpace.sm) {
                            if let key = printed.key { fact("polkaPiece.structure.key", key.text) }
                            if let meter = printed.meter { fact("polkaPiece.structure.meter", meter) }
                            if let tempo = printed.tempo { fact("polkaPiece.structure.tempo", tempo) }
                        }
                        Text(text["polkaPiece.structure.unchanged"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
                    }
                    .padding(.horizontal, PolkaSpace.lg)
                } else {
                    VStack(spacing: 0) {
                        row(at: 0, address: text["polkaPiece.structure.first"], spoken: ([text["polkaPiece.structure.first.spoken"]] + start).joined(separator: ", "), words: start)
                        ForEach(printed.changes, id: \.onset) { row(at: $0.onset, address: $0.address, spoken: $0.spoken, words: [$0.text]) }
                    }
                }
                if let key = printed.key, key.state != .notes { unstated(key).padding(.horizontal, PolkaSpace.lg) }
            }
            .padding(.bottom, printed.changes.isEmpty || printed.key?.state != .notes ? PolkaSpace.lg : 0)
        }
    }

    /// The key and the meter the piece starts with, and its tempo on a line of its own.
    private var start: [String] {
        [[printed.key?.text, printed.meter].compactMap { $0 }.joined(separator: " · "), printed.tempo ?? ""].filter { !$0.isEmpty }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text[name]).polkaText(PolkaType.cardPlaceLabel).foregroundStyle(PolkaColor.textMuted)
            Text(value).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private func row(at tick: Double, address: String, spoken: String, words: [String]) -> some View {
        Button { look(tick) } label: {
            HStack(spacing: PolkaSpace.md) {
                Text(address).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2).frame(minWidth: PolkaMeasure.wholeChangeBar, alignment: .leading)
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    ForEach(words, id: \.self) { Text($0).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink) }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .overlay(alignment: .top) { PolkaRule() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(text["polkaPiece.structure.look"])
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { look(tick) }
    }

    /// The key is not stated: the guess to agree with, or another; the musician's own says whose it is, and can be changed.
    @ViewBuilder private func unstated(_ key: StructureAnswer.Key) -> some View {
        if key.state == .own {
            Button { naming = true } label: {
                Text(text["polkaPiece.structure.key.own"]).polkaText(PolkaType.basisTag).foregroundStyle(PolkaColor.ink)
                    .padding(.horizontal, PolkaSize.basisTagPaddingX)
                    .frame(minHeight: PolkaSize.basisTagHeight)
                    .overlay { Capsule().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaSize.basisTagBorder) }
                    .frame(minHeight: PolkaSize.basisTagHit)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.basisTagRadius))
            .disabled(key.others.isEmpty)
            .accessibilityHint(key.others.isEmpty ? "" : text["polkaPiece.structure.key.change"])
            .polkaPopover(isPresented: $naming) { keys(key) }
        } else {
            PolkaMissingLine(words: text["polkaPiece.structure.key.none"])
            if !key.others.isEmpty {
                PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: PolkaSpace.sm) {
                    Button(key.name) { name(key.named) }.buttonStyle(.polka(.normal, place: .panel)).accessibilityIdentifier("ml-key-guessed")
                    Button(text["polkaPiece.structure.key.other"]) { naming = true }.buttonStyle(.polka(.normal, place: .panel))
                        .polkaPopover(isPresented: $naming) { keys(key) }
                        .accessibilityIdentifier("ml-key-other")
                }
            }
        }
    }

    /// The keys to choose from, the major ones beside the minor.
    private func keys(_ key: StructureAnswer.Key) -> some View {
        let columns = Dictionary(grouping: key.others, by: \.mode).sorted { $0.key < $1.key }
        return ScrollView {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                ForEach(columns, id: \.key) { _, keys in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(keys, id: \.self) { other in
                            Button {
                                naming = false
                                name(other)
                            } label: {
                                Text(other.name).polkaText(PolkaType.body).padding(.horizontal, PolkaSpace.md)
                                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
                        }
                    }
                }
            }
            .fixedSize()
            .padding(PolkaSpace.sm)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// «Новое и повторы»: how many bars are new, the two that colour them in the notes, the Play of what is coloured, how it is counted, and the same of each
/// of the musician's sections, whose row leads to it.
private struct PolkaNoveltyCard: View {
    let novelty: StructureCount.Novelty
    @ObservedObject var structure: PolkaStructure
    @ObservedObject var alone: PolkaHeardAlone<PolkaStructure.Tint>
    let session: PolkaPieceSession
    let look: (Double) -> Void

    private var text: UIText { session.text }

    var body: some View {
        PolkaStripeCard(ground: .determined) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaCardTitle(title: text["polkaPiece.structure.news"], ground: .determined)
                    HStack(spacing: PolkaSpace.md) {
                        Text(text.format("polkaPiece.structure.count", String(novelty.new), String(novelty.bars))).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink)
                        Spacer(minLength: 0)
                        if let tint = structure.tint {
                            let sounding = alone.sounding == tint
                            PolkaRoundPlay(sounding: sounding, name: text[sounding ? "polkaPiece.structure.stop" : "polkaPiece.structure.hear.\(tint.rawValue)"], size: PolkaSize.touchMin,
                                           press: structure.hear)
                                .polkaUnavailable(session.soundWaits)
                                .accessibilityIdentifier("ml-structure-hear")
                        }
                    }
                    .frame(minHeight: PolkaSize.touchMin)
                    HStack(spacing: PolkaSpace.sm) {
                        tint(.new)
                        tint(.repeats)
                    }
                    if novelty.sections.isEmpty { counted }
                }
                .padding(PolkaSpace.lg)
                ForEach(novelty.sections, id: \.onset, content: section)
            }
        }
    }

    private func tint(_ tint: PolkaStructure.Tint) -> some View {
        let on = structure.tint == tint
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        return Button { structure.touch(tint) } label: {
            HStack(spacing: PolkaSpace.sm) {
                shape.fill(on ? PolkaColor.app.opacity(PolkaMeasure.wholeNewTint) : Color.clear)
                    .overlay { shape.strokeBorder(PolkaColor.app, lineWidth: PolkaMeasure.controlBorderWidth) }
                    .frame(width: PolkaMeasure.wholeTintSwatch, height: PolkaMeasure.wholeTintSwatch)
                    .accessibilityHidden(true)
                Text(text["polkaPiece.structure.\(tint.rawValue)"]).polkaText(PolkaType.label).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.controlCompact)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: on))
        .polkaSelected(on)
        .polkaUnavailable(structure.places(of: tint)?.isEmpty == true ? text["polkaPiece.structure.tint.none"] : nil, hint: text["polkaPiece.structure.tint.hint"])
        .accessibilityIdentifier("ml-structure-\(tint.rawValue)")
    }

    /// «Как посчитано», folded.
    @ViewBuilder private var counted: some View {
        Button { structure.explained.toggle() } label: {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(structure.explained ? .down : .right, size: PolkaMeasure.lackingSign).accessibilityHidden(true)
                Text(text["polkaPiece.structure.counted"]).polkaText(PolkaType.caption)
            }
            .foregroundStyle(PolkaColor.textMuted)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityValue(text[structure.explained ? "polkaPiece.structure.counted.open" : "polkaPiece.structure.counted.closed"])
        if structure.explained {
            Text(text["polkaPiece.structure.counted.words"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func section(_ section: StructureCount.Section) -> some View {
        Button { look(section.onset) } label: {
            ViewThatFits(in: .horizontal) {
                sectionRow(section, says: section.text)
                sectionRow(section, says: section.short)
            }
            .padding(.horizontal, PolkaSpace.lg)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .overlay(alignment: .top) { PolkaRule() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([section.name ?? text["polkaPiece.playNow.section"], section.addressSpoken, section.spoken].joined(separator: ", "))
        .accessibilityHint(text["polkaPiece.structure.look"])
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { look(section.onset) }
    }

    private func sectionRow(_ section: StructureCount.Section, says: String) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            if let name = section.name { Text(name).polkaText(PolkaType.handMark.sized(PolkaMeasure.phraseName)).foregroundStyle(PolkaColor.pencil).lineLimit(1) }
            Text(section.address).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
            Spacer(minLength: 0)
            Text(says).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink).lineLimit(1)
        }
    }
}
