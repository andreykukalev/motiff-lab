import SwiftUI

/// The strip of the piece opened last at the library's foot (kit rules, «Библиотека: плотный список», «Открытая пьеса»;
/// canvas L2-01, L2-04): «Открыта» or, with the button that pauses it, «Звучит»; its title, where it was left and the way
/// back to it. It stands there only while its row is not in view or while it sounds. While a take of the piece is recorded its `plaque` stands in place of
/// «Звучит» (E-takes-19).
struct PolkaLibraryOpenBar: View {
    let entry: LibraryEntry
    /// The piece sounds under the library (`PolkaLibrarySound`).
    let sounding: Bool
    let plaque: PolkaFramePlaque?
    let narrow: Bool
    @ObservedObject var row: PolkaLibraryOpenRow
    let text: UIText
    let pause: () -> Void
    let show: () -> Void
    @EnvironmentObject private var facts: PolkaLibraryFacts

    var body: some View {
        if sounding || !row.inView {
            HStack(spacing: PolkaSpace.md) {
                if let plaque {
                    plaque.view.layoutPriority(1)
                } else {
                    if sounding { pauseButton }
                    PolkaLibraryOpenPill(words: text[sounding ? "polkaLibrary.sounding" : "polkaLibrary.open"])
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                        title.fixedSize()
                        whereLeft.fixedSize()
                    }
                    title
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                // In a narrow window the plaque's name alone leads back.
                if plaque == nil || !narrow { back }
            }
            .padding(.horizontal, PolkaSpace.lg)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.libraryOpenBar)
            .polkaCatches()
            .background { PolkaColor.paper.ignoresSafeArea(edges: .bottom) }
            .overlay(alignment: .top) { Rectangle().fill(PolkaColor.controlBorder).frame(height: PolkaMeasure.controlBorderWidth) }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-library-open")
            .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
        }
    }

    private var back: some View {
        Button(text[entry.sources.contains(.recording) && !entry.sources.contains(.notes) ? "polkaLibrary.toRecording" : "polkaLibrary.toNotes"], action: show)
            .buttonStyle(.polka(.main, place: .panel))
            .fixedSize()
    }

    private var pauseButton: some View {
        Button(action: pause) {
            PolkaIcon(.pause, size: PolkaMeasure.iconLarge)
                .foregroundStyle(PolkaColor.onBrass)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .background(PolkaColor.brass, in: Circle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(text["polkaPiece.pause"])
        .help(text["polkaPiece.pause"])
    }

    private var title: some View {
        Text(entry.title).font(PolkaType.titlePanel.sized(PolkaLibraryMeasure.titleSize).font).foregroundStyle(PolkaColor.ink).lineLimit(1)
    }

    /// Where it was left: the musician's name of the place in their hand, with its bars after it.
    @ViewBuilder private var whereLeft: some View {
        let left = PolkaLibraryFactsWords.place(facts.cards[entry.url], entry: entry, text: text)
        PolkaLibraryFactsWords.placeText(left, text: text).foregroundStyle(PolkaColor.text2)
        if case let .own(_, _, address) = left {
            Text(PolkaLibraryFactsWords.bars(address, text: text)).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.textMuted)
        }
    }
}
