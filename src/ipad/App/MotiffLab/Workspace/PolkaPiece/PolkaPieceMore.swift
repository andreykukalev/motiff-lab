import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102): «Как читать», the pages turned one at a time or the piece as one scroll,
/// «Полстраницы вперёд» under that choice (brief 4.2.4, the owner's answer 1 of 7.22: off until turned on here), the
/// bars even or dense and the notes' size, «Игра с листа», and «Сведения о пьесе» (Andrei, 2026-12-16: the details open
/// from here too; the canvas does not draw the row, so it stands after «Игра с листа») and «Что делает касание» (brief
/// 4.2.15, the owner's answer 10 of 7.22; not drawn either, so it stands last). Its other rows (what shows in the
/// notes, another key, the settings) are the later stages'. Every choice is its owner's: PageViewModel, the device's
/// settings, the piece's step of «Ноты крупнее»; this only shows and asks them.
struct PolkaPieceMore: View {
    let session: PolkaPieceSession
    /// Opens «Сведения о пьесе»; nil for a piece the library has no line for.
    let details: (() -> Void)?
    /// Opens «Что делает касание».
    let touches: () -> Void
    let close: () -> Void
    @ObservedObject private var pageViews = PageViewModel.shared
    @ObservedObject private var settings = DeviceSettings.shared
    @ObservedObject private var largerNotes: LargerNotesModel

    init(session: PolkaPieceSession, details: (() -> Void)? = nil, touches: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        self.details = details
        self.touches = touches
        self.close = close
        largerNotes = session.score.largerNotes
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text["polkaPiece.more.reading"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            row(text["polkaPiece.more.turning"]) {
                PolkaSegments(name: text["polkaPiece.more.turning"], options: [
                    PolkaOption(value: PageViewSettings.Turning.pages, title: text["polkaPiece.more.pages"]),
                    PolkaOption(value: PageViewSettings.Turning.scroll, title: text["polkaPiece.more.scroll"]),
                ], selection: Binding(get: { pageViews.settings.turning }, set: { pageViews.choose($0) }))
            }
            PolkaToggle(title: text["polkaPiece.more.ahead"],
                        isOn: Binding(get: { pageViews.settings.ahead }, set: { pageViews.choose(ahead: $0) }))
            row(text["polkaPiece.more.bars"]) {
                PolkaSegments(name: text["polkaPiece.more.bars"], options: [
                    PolkaOption(value: true, title: text["polkaPiece.more.even"]),
                    PolkaOption(value: false, title: text["polkaPiece.more.dense"]),
                ], selection: Binding(get: { settings.isOn("score.evenBars") }, set: { session.chooseEvenBars($0) }))
            }
            if let size = largerNotes.answer {
                row(text["polkaPiece.more.size"]) {
                    PolkaTempo(value: text.format("polkaPiece.percent", String(size.percent)), caption: nil,
                               name: text["polkaPiece.more.size"],
                               slower: PolkaAction(title: text["polkaPiece.more.smaller"]) { session.score.chooseLargerNotes(by: -1) },
                               faster: PolkaAction(title: text["polkaPiece.more.larger"]) { session.score.chooseLargerNotes(by: 1) },
                               canSlow: size.step > 0, canSpeed: size.step < size.maxStep, surface: .paper)
                }
            }
            PolkaRule()
            item(text["polkaPiece.sightReading"], detail: text["polkaPiece.sightReading.detail"]) { session.startSightReading() }
            if let details { item(text["polkaLibrary.details"], action: details) }
            item(text["polkaPiece.more.touches"], action: touches)
        }
        .frame(width: PolkaSize.panelWidth)
    }

    private func item(_ title: String, detail: String? = nil, action: @escaping () -> Void) -> some View {
        PolkaMoreItem(title: title, detail: detail, close: close, action: action)
    }

    /// A row of «Как читать»: its name, then its choice.
    private func row<Choice: View>(_ name: String, @ViewBuilder choice: () -> Choice) -> some View {
        HStack(spacing: PolkaSpace.md) {
            Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            choice()
        }
    }
}

/// «Ещё» at the top bar's end (canvas B-102), on the notes' screen and the recording's: the button and what it opens
/// under it, which gets the way to close it.
struct PolkaMoreButton<Content: View>: View {
    /// What VoiceOver calls the button.
    let name: String
    @ViewBuilder let content: (_ close: @escaping () -> Void) -> Content
    @State private var open = false

    var body: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            open = true
        } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        .accessibilityLabel(name)
        .polkaPopover(isPresented: $open) {
            content { open = false }
        }
    }
}

/// A row of «Ещё» that closes it and opens what it names, on the notes' screen and the recording's.
struct PolkaMoreItem: View {
    let title: String
    var detail: String?
    let close: () -> Void
    let action: () -> Void

    var body: some View {
        Button {
            close()
            action()
        } label: {
            PolkaTitleAndDetail(title: title, detail: detail)
                .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
                .padding(.horizontal, PolkaSpace.sm)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
    }
}
