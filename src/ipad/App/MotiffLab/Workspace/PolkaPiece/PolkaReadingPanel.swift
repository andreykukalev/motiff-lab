import SwiftUI

/// «Помощь в чтении» (canvas IN-29; brief 4.5.7 to 4.5.9), opened from «Инструменты» for the chosen place: its three
/// sections, «Названия» (PolkaReadingNames), «Пальцы» (PolkaReadingFingers) and «Знаки» (PolkaReadingSigns), one shown at a time,
/// chosen in the row under the panel's header (PolkaReadingTabs). The screen's PolkaPiecePanels gives it the panel's frame. No
/// section says how the musician reads (brief 7.1 rule 19).
struct PolkaReadingPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var reading: ReadingHelpModel
    /// Opens the pencil with its boundary tool.
    let markPhrase: () -> Void
    /// Brings this panel back over the notes from behind them.
    let show: () -> Void

    var body: some View {
        Group {
            switch reading.section {
            case .names: PolkaReadingNames(session: session, selection: session.score.selectionModel, reading: reading)
            case .fingers: PolkaReadingFingers(session: session, markPhrase: markPhrase, show: show)
            case .signs: PolkaReadingSigns(session: session, selection: session.score.selectionModel, reading: reading)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-reading-panel")
    }
}

/// «Названия | Пальцы | Знаки», the row under the header of «Помощь в чтении».
struct PolkaReadingTabs: View {
    @ObservedObject var reading: ReadingHelpModel
    let text: UIText

    var body: some View {
        PolkaSegments(name: text["polkaPiece.reading"],
                      options: ReadingHelpModel.Section.allCases.map { PolkaOption(value: $0, title: text["polkaPiece.reading.section.\($0.rawValue)"]) },
                      selection: $reading.section)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
            .background(PolkaColor.paper)
            .overlay(alignment: .bottom) { PolkaRule() }
    }
}

/// «Названия» of «Помощь в чтении» (canvas B-22): «Подписи опорных нот», a switch that writes the names of the few reference
/// notes music-core picks (the first in each hand, the one after a leap, those on ledger lines) at them in the notes; and «Как
/// отличить»: what the app writes is printed, in its colour and frame, and the musician's marks stay their hand. The switch
/// needs a place: with none it cannot act, and the first line says so with the way to choose one (PolkaNoPlaceLine).
struct PolkaReadingNames: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if selection.selection == nil { PolkaNoPlaceLine(session: session) }
            PolkaCard(row: true) {
                PolkaToggle(title: text["polkaPiece.reading.anchors"], detail: text["polkaPiece.reading.anchors.detail"],
                            isOn: Binding(get: { reading.anchorsOn }, set: { session.score.reading.showAnchors($0) }),
                            unavailable: PolkaNoPlaceLine.waits(selection.selection, text), framed: true)
                    .accessibilityIdentifier("ml-reading-anchors")
            }
            PolkaMoreHeading(words: text["polkaPiece.reading.tell"])
            PolkaCard {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    sample(PolkaAppMark(words: text["polkaPiece.reading.tell.sample"]), text["polkaPiece.reading.tell.app"])
                    sample(Text(text["polkaPiece.reading.tell.yours.sample"]).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil),
                           text["polkaPiece.reading.tell.yours"])
                }
            }
        }
    }

    /// A line of «Как отличить»: the mark as it looks in the notes and what it is; the mark is a picture, the words say it.
    private func sample(_ mark: some View, _ words: String) -> some View {
        HStack(spacing: PolkaSpace.md) {
            mark.frame(minWidth: PolkaSize.control).accessibilityHidden(true)
            Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What the app writes in the notes, as it looks there (kit rules, «Отметки в нотах»): printed in `app-label`, in the
/// `app` colour and frame; score.css `.head-mark.anchor` is the same look on the page.
struct PolkaAppMark: View {
    let words: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        Text(words).polkaText(PolkaType.appLabel).foregroundStyle(PolkaColor.app)
            .padding(.horizontal, PolkaSpace.xs)
            .padding(.vertical, PolkaSpace.xxs)
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.app, lineWidth: PolkaSize.lineWidth) }
    }
}

/// «Знаки» of «Помощь в чтении» (canvas B-107; brief 4.5.7), under «Знаки в 1–8»: the signs drawn in the chosen place's bars, as music-core lists them
/// in the order they first appear, each with its one line and where it stands, in numerals («9.»; VoiceOver hears
/// music-core's words, «такт 9»; `PolkaSignWords`). A row chosen frames its sign in the
/// notes and brings it into view; chosen again, or the section left, the frame goes. The list is music-core's
/// (`understand`'s "signs"), read off the main thread: its first frame does not wait for it.
struct PolkaReadingSigns: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    /// From a window back to the notes, where what was touched shows.
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }

    var body: some View {
        let place = selection.selection
        let title = PolkaSignWords.title(place.map { session.address(of: $0) }, text)
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaPanelHeading(title: title.shown, spoken: title.spoken)
            if place == nil {
                PolkaNoPlaceLine(session: session)
            } else if let signs = reading.signs {
                if signs.isEmpty { PolkaMissingLine(words: text["polkaPiece.signs.none"]) }
                ForEach(Array(signs.enumerated()), id: \.offset) { index, sign in
                    row(sign, chosen: reading.chosenSign == index) {
                        session.score.reading.chooseSign(index)
                        if reading.chosenSign != nil { leave?.perform() }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-signs-panel")
        .task(id: place.map { [$0.onset, $0.end] }) { await session.score.reading.readSigns() }
        .onDisappear { session.score.reading.closeSigns() }
    }

    private func row(_ sign: Understanding.Sign, chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(sign.text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                let place = PolkaSignWords.place(sign, beats: session.player.barBeats)
                if !place.isEmpty {
                    Text(place).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen))
        .polkaSelected(chosen)
        .accessibilityLabel([sign.text, sign.place].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint(text["polkaPiece.signs.row.hint"])
        .help(text["polkaPiece.signs.row.hint"])
    }
}

/// What «Знаки» writes of bars (kit «Такты числами»; canvas B-107): numerals on the screen, words for
/// VoiceOver.
enum PolkaSignWords {
    /// The section's heading: «Знаки в 1–8», said «Знаки, такты 1–8»; with no place chosen, «Знаки».
    static func title(_ place: BarSpan?, _ text: UIText) -> (shown: String, spoken: String) {
        guard let place else { return (text["polkaPiece.signs"], text["polkaPiece.signs"]) }
        return (text.format("polkaPiece.signs.in", place.text), text.format("polkaPiece.signs.in.spoken", place.words(text)))
    }

    /// Where a sign stands: the bar it is first drawn in, «9.»; music-core's own words for a sign every line starts
    /// with, which is in no one bar, and before the beats are read.
    static func place(_ sign: Understanding.Sign, beats: BarBeats) -> String {
        guard let bar = sign.tick.flatMap(beats.at)?.bar else { return sign.place }
        return barsSpan(bar, bar, pickupBeat: beats.pickupBeat)
    }
}
