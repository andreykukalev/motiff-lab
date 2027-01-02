import SwiftUI

/// «Черновики пьесы» (canvas B-34, B-35; brief 4.10.10), from «Ещё»: every draft of the piece by its name with the bars it was taken from, how many
/// tries it has and when it was made; a touch opens its sheet, «⋯» renames or deletes it; under it its try that stands in the piece, with the way back. With none it says what a
/// draft is and offers the chosen place.
struct PolkaDraftsPanel: View {
    @ObservedObject var drafts: PolkaDrafts
    @ObservedObject var standing: PolkaStandingTries
    /// The name of the place chosen; nil with none.
    let place: String?
    let text: UIText
    let layout: PolkaPiecePanelLayout
    /// The bars a stretch of the piece is.
    let bars: (Range<Double>) -> BarSpan?
    /// Opens «Взять в черновик».
    let take: () -> Void
    let close: () -> Void
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaDraft.list"], icon: .draft, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let why = drafts.refused { PolkaMissingLine(words: why) }
                if let listed = drafts.listed {
                    if listed.isEmpty { none } else { list(listed) }
                }
            }
        }
        .task { await drafts.read() }
    }

    @ViewBuilder private func list(_ listed: [PolkaDrafts.Listed]) -> some View {
        PolkaPanelHeading(title: text["polkaDraft.list.here"], count: listed.count)
        VStack(spacing: 0) {
            ForEach(listed) { one in
                if one.id != listed.first?.id { PolkaRule() }
                PolkaDraftListRow(listed: one, text: text, show: {
                    drafts.show(one.draft)
                    leave?()
                }, rename: { drafts.naming = one.draft }, delete: { drafts.remove(one.draft) })
                ForEach(standing.tries.filter { $0.draft == one.id }, id: \.onset) { PolkaStandingTryRow(standing: standing, one: $0, bars: bars($0.ticks), text: text) }
            }
        }
        .polkaDraftCard()
    }

    /// Nothing yet: in one card what a draft is, and the way to the first (B-35).
    private var none: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(text["polkaDraft.none"]).polkaText(PolkaType.overline)
                Text(text["polkaDraft.none.line"]).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let place {
                PolkaRule()
                Button(action: take) {
                    HStack(spacing: PolkaSpace.md) {
                        PolkaIcon(.draft, size: PolkaMeasure.moreIcon)
                            .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
                            .background(PolkaColor.track, in: Circle())
                        Text(text.format("polkaDraft.take.named", place)).polkaText(PolkaType.label).multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                    }
                    .padding(.horizontal, PolkaSpace.md)
                    .frame(minHeight: PolkaSize.control)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: 0))
                .accessibilityIdentifier("ml-drafts-take")
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .polkaDraftCard()
    }
}

private extension View {
    /// The white card of the panel's rows.
    func polkaDraftCard() -> some View {
        polkaRaised()
    }
}

/// A draft of the list.
struct PolkaDraftListRow: View {
    let listed: PolkaDrafts.Listed
    let text: UIText
    let show: () -> Void
    let rename: () -> Void
    let delete: () -> Void

    /// Its name is only its bars: they stand once, not as a name in the musician's hand.
    private var namedByBars: Bool { listed.draft.name == listed.bars?.text }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: show) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(.draft, size: PolkaMeasure.iconMedium)
                        .frame(width: PolkaToolMeasure.draftTile, height: PolkaToolMeasure.draftTile)
                        .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                        name
                        Text(Self.line(listed, text)).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                }
                .foregroundStyle(PolkaColor.ink)
                .padding(.leading, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.sm)
                .frame(minHeight: PolkaToolMeasure.draftRow)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(spoken)
            .accessibilityIdentifier("ml-draft")
            PolkaRowMenu(name: text["polkaDraft.more"], of: listed.draft.name) { PolkaDraftMoreItems(text: text, close: $0, rename: rename, delete: delete) }
        }
        .padding(.trailing, PolkaSpace.xs)
    }

    @ViewBuilder private var name: some View {
        if namedByBars {
            Text(listed.draft.name).polkaText(PolkaType.label)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                Text(listed.draft.name).polkaText(PolkaType.handMark).lineLimit(1)
                if let bars = listed.bars { Text(bars.text).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted).fixedSize() }
            }
        }
    }

    private var spoken: String {
        [namedByBars ? nil : listed.draft.name, listed.bars?.words(text), Self.line(listed, text)].compactMap { $0 }.joined(separator: ", ")
    }

    /// «2 пробы · взят 7 декабря».
    static func line(_ listed: PolkaDrafts.Listed, now: Date = Date(), zone: TimeZone = .current, _ text: UIText) -> String {
        [listed.tries > 0 ? text.count("polkaDraft.tries", listed.tries) : nil,
         listed.draft.madeAt.map { text.format("polkaDraft.made.on", text.day($0, now: now, zone: zone)) }].compactMap { $0 }.joined(separator: " · ")
    }
}

/// What «⋯» does with a draft, in the list and on its sheet.
struct PolkaDraftMoreItems: View {
    let text: UIText
    let close: () -> Void
    let rename: () -> Void
    let delete: () -> Void

    var body: some View {
        PolkaMenuItem(title: text["polkaDraft.rename"], sign: .text, close: close, action: rename)
        PolkaMenuItem(title: text["polkaDraft.delete"], sign: .trash, danger: true, close: close, action: delete)
    }
}

private struct PolkaOpensDraftsKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Opens «Черновики пьесы» on the screen of the piece's main notes; nil elsewhere.
    var polkaOpensDrafts: (() -> Void)? {
        get { self[PolkaOpensDraftsKey.self] }
        set { self[PolkaOpensDraftsKey.self] = newValue }
    }
}

/// «Черновики ›» in «Ещё» (B-102).
struct PolkaDraftsRow: View {
    let text: UIText
    let close: () -> Void
    @Environment(\.polkaOpensDrafts) private var open

    var body: some View {
        if let open {
            PolkaMoreRow(title: text["polkaDraft.list.row"], sign: .icon(.draft), close: close, action: open).accessibilityIdentifier("ml-more-drafts")
        }
    }
}
