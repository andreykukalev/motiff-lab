import SwiftUI

// An accompaniment by a pattern on the chords of the draft's place (canvas B-32, B-50; brief 4.10.25): the app builds its notes by a rule, without AI.

/// The patterns in «Новая проба», each with its picture; a touch shows one on the sheet, in the panel where it is put.
struct PolkaAccompanimentTiles: View {
    @ObservedObject var offers: PolkaDraftOffers
    let text: UIText
    /// Opens «Сопровождение».
    let open: () -> Void
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: PolkaToolMeasure.styleGap), count: 2)

    var body: some View {
        if let patterns = offers.patterns {
            PolkaMoreHeading(words: text["polkaDraft.styles"])
            if let reason = patterns.reason {
                PolkaMissingLine(words: reason).padding(.horizontal, PolkaSpace.sm)
            } else {
                LazyVGrid(columns: Self.columns, spacing: PolkaToolMeasure.styleGap) {
                    ForEach(patterns.styles) { tile($0) }
                }
                PolkaMoreItem(title: text["polkaDraft.styles.all"], sign: .icon(.loop), close: {}, action: open)
                    .accessibilityIdentifier("ml-draft-styles")
            }
        }
    }

    private func tile(_ style: DraftAccompanimentsAnswer.Style) -> some View {
        Button {
            offers.show(style)
            open()
        } label: {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                PolkaAccompanimentPicture(bar: style.bar)
                Spacer(minLength: 0)
                Text(style.title).polkaText(PolkaType.label).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(PolkaSpace.md)
            .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.styleTile, alignment: .leading)
            .overlay(alignment: .topTrailing) {
                Text(style.sign).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).monospacedDigit().padding(PolkaSpace.sm)
            }
        }
        .buttonStyle(PolkaPresetStyle(chosen: false, cornerRadius: PolkaRadius.lg))
        .accessibilityLabel(text.format("polkaDraft.style", style.title, style.said(text)))
        .accessibilityIdentifier("ml-draft-style-\(style.style)")
    }
}

private extension DraftAccompanimentsAnswer.Style {
    var signature: String { meter.map(String.init).joined(separator: "/") }

    /// «≠ 4/4»: not the place's meter.
    var sign: String { own ? signature : "≠ \(signature)" }

    /// «размер отличается, 4/4».
    func said(_ text: UIText) -> String { text.format(own ? "polkaDraft.style.own" : "polkaDraft.style.other", signature) }
}

/// A bar of a pattern: its notes as dots, by when and how high they sound.
private struct PolkaAccompanimentPicture: View {
    let bar: DraftAccompanimentsAnswer.Style.Bar

    var body: some View {
        Canvas { context, size in
            let dot = PolkaToolMeasure.styleNote
            let notes = bar.notes.compactMap { note in note.first.flatMap { onset in note.last.map { (onset: onset, pitch: $0) } } }
            let low = notes.map(\.pitch).min() ?? 0, high = notes.map(\.pitch).max() ?? 0
            for note in notes {
                let along = CGFloat(note.onset) / CGFloat(max(bar.length, 1))
                let up = high == low ? 0 : CGFloat(note.pitch - low) / CGFloat(high - low)
                let place = CGRect(x: along * (size.width - dot), y: (1 - up) * (size.height - dot), width: dot, height: dot)
                context.fill(Path(ellipseIn: place), with: .color(PolkaColor.app))
            }
        }
        .frame(width: PolkaToolMeasure.stylePictureWidth, height: PolkaToolMeasure.stylePictureHeight)
        .accessibilityHidden(true)
    }
}

/// «Сопровождение» (canvas B-50): one of the patterns, which the sheet shows and plays before it is put; the button at the foot makes it a try.
struct PolkaAccompanimentPanel: View {
    let layout: PolkaPiecePanelLayout
    @ObservedObject var offers: PolkaDraftOffers
    @ObservedObject var draft: PolkaDraft
    let text: UIText
    let close: () -> Void

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaDraft.style.title"], icon: .loop, place: place, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let reason = offers.patterns?.reason {
                    PolkaMissingLine(words: reason)
                } else if let patterns = offers.patterns {
                    PolkaPanelHeading(title: text["polkaDraft.style.pattern"])
                    PolkaTryCard(items: patterns.styles, id: \.style) { style in
                        PolkaTryChoice(title: style.title, chosen: offers.style == style, reason: nil, at: text.format("polkaDraft.style.\(style.own ? "same" : "in")", style.signature),
                                       told: style.own ? nil : text.format("polkaDraft.style.apart", style.signature)) { offers.show(style) }
                            .accessibilityIdentifier("ml-style-\(style.style)")
                    }
                }
            }
        } footer: {
            PolkaAccompanimentFoot(offers: offers, draft: draft, sound: draft.sound, text: text, close: close)
        }
        .task(id: draft.place) {
            await offers.read()
            if offers.style == nil, let first = offers.patterns?.styles.first { offers.show(first) }
        }
    }

    /// «для места Тема 1–8».
    private var place: PolkaPanelPlace? {
        draft.bars.map { bars in
            PolkaPanelPlace(name: draft.name == bars.text ? "" : draft.name, handwritten: false, bars: bars.text, before: text["polkaDraft.style.for"], barsSpoken: bars.words(text))
        }
    }
}

/// «Послушать» and «Положить пробой», and that no AI makes the notes.
private struct PolkaAccompanimentFoot: View {
    @ObservedObject var offers: PolkaDraftOffers
    @ObservedObject var draft: PolkaDraft
    @ObservedObject var sound: PolkaDraftSound
    let text: UIText
    let close: () -> Void

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { buttons }
                VStack(spacing: PolkaSpace.sm) { buttons }
            }
            .disabled(offers.shown == nil)
            Text(text["polkaDraft.style.noAI"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var buttons: some View {
        let sounds = sound.playing && draft.row?.offered == true
        Button { if let shown = offers.shown { offers.hear(shown) } } label: {
            Label { Text(text[sounds ? "polkaDraft.offer.pause" : "polkaDraft.offer.hear"]).fixedSize() } icon: { PolkaIcon(sounds ? .pause : .play, size: PolkaMeasure.iconMedium) }
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.normal, place: .panel))
        .accessibilityIdentifier("ml-offer-hear")
        Button {
            guard let shown = offers.shown else { return }
            offers.put(shown)
            close()
        } label: {
            Label { Text(text["polkaDraft.offer.put"]).fixedSize() } icon: { PolkaIcon(.check, size: PolkaMeasure.iconMedium) }.frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main, place: .panel))
        .accessibilityIdentifier("ml-offer-put")
    }
}
