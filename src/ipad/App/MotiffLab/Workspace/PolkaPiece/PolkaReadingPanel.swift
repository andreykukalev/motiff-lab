import SwiftUI

/// «Помощь в чтении» (canvas B-22; brief 4.5.7 to 4.5.9), opened from «Инструменты» for the chosen place: «Подписи
/// опорных нот», a switch that writes the names of the few reference notes music-core picks (the first in each hand,
/// the one after a leap, those on ledger lines) at them in the notes; «Объяснить знаки в этих тактах» and «Подсказка
/// пальцев», each opening its panel in this one's place; «Свои цифры пальцев», which turns the pencil's fingers' tool on
/// (PolkaFingersRow) until the pencil's capsule carries it; and «Как отличить»: what the app writes is printed, in its
/// colour and frame, and the musician's marks stay their hand. Every row needs a place: with none they cannot act and
/// say what to do. No row says how the musician reads (brief 7.1 rule 19).
struct PolkaReadingPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens another panel in this one's place.
    let open: (PolkaPieceScreen.Panel) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, open: @escaping (PolkaPieceScreen.Panel) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading
        self.layout = layout
        self.close = close
        self.resize = resize
        self.open = open
    }

    private var text: UIText { session.text }

    /// Why a row cannot act: there is no place.
    private var waits: String? {
        selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaMoreHeading(words: text["polkaPiece.reading.show"])
                PolkaCard {
                    VStack(alignment: .leading, spacing: 0) {
                        PolkaToggle(title: text["polkaPiece.reading.anchors"], detail: text["polkaPiece.reading.anchors.detail"],
                                    isOn: Binding(get: { reading.anchorsOn }, set: { session.score.showAnchors($0) }),
                                    unavailable: waits)
                            .accessibilityIdentifier("ml-reading-anchors")
                        PolkaRule(colour: PolkaColor.hair)
                        PolkaReadingRow(title: text["polkaPiece.reading.signs"], detail: text["polkaPiece.reading.signs.detail"], waits: waits) {
                            open(.signs)
                        }
                        .accessibilityIdentifier("ml-reading-signs")
                        PolkaRule(colour: PolkaColor.hair)
                        PolkaReadingRow(title: text["polkaPiece.fingers"], detail: text["polkaPiece.fingers.detail"], waits: waits) {
                            open(.fingering)
                        }
                        .accessibilityIdentifier("ml-reading-fingers")
                        PolkaRule(colour: PolkaColor.hair)
                        PolkaReadingRow(title: text["polkaPiece.fingers.tool"], detail: text["polkaPiece.fingers.tool.detail"], waits: nil) {
                            session.score.takeFingers(.tool)
                            close()
                        }
                        .accessibilityIdentifier("ml-reading-own-fingers")
                    }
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
            .accessibilityIdentifier("ml-reading-panel")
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
/// `app` colour and frame; score.css `.head-mark.suggested` is the same look on the page.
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

/// A row of a tool's panel that opens what it names: its name with a caption under it and an arrow at its end (B-22);
/// while it cannot act (`waits`) it is `nodata` and says why.
struct PolkaReadingRow: View {
    let title: String
    let detail: String?
    let waits: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaTitleAndDetail(title: title, detail: detail, enabled: waits == nil)
                Spacer(minLength: 0)
                PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(waits == nil ? PolkaColor.ink : PolkaColor.nodata)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaUnavailable(waits, hint: detail ?? "")
    }
}

/// What a panel says where it has nothing to show (kit rules, «Нет контекста»: a grey line of two to four words with
/// the `nodata` sign, what to do right under it): the words in `label-sm`, `text-muted`.
struct PolkaMissingLine: View {
    let words: String

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.nodata, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.nodata).accessibilityHidden(true)
            Text(words).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// «Знаки в тактах» (canvas B-107; brief 4.5.7): the signs drawn in the chosen place's bars, as music-core lists them
/// in the order they first appear, each with its one line and where it stands. A row chosen frames its sign in the
/// notes and brings it into view; chosen again, or the panel closed, the frame goes. The list is music-core's
/// (`understand`'s "signs"), read off the main thread: the panel's first frame does not wait for it.
struct PolkaSignsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading
        self.layout = layout
        self.close = close
        self.resize = resize
    }

    private var text: UIText { session.text }

    var body: some View {
        let place = selection.selection
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.signs"], icon: .read,
                            place: place.map { session.panelPlace($0) }, text: text, close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                if place == nil {
                    PolkaMissingLine(words: text["polkaPiece.choosePlaceFirst"])
                } else if let signs = reading.signs {
                    if signs.isEmpty { PolkaMissingLine(words: text["polkaPiece.signs.none"]) }
                    ForEach(Array(signs.enumerated()), id: \.offset) { index, sign in
                        row(sign, chosen: reading.chosenSign == index) { session.score.chooseSign(index) }
                    }
                }
            }
            .accessibilityIdentifier("ml-signs-panel")
        }
        .task(id: place.map { [$0.onset, $0.end] }) { await session.score.readSigns() }
        .onDisappear { session.score.closeSigns() }
    }

    private func row(_ sign: Understanding.Sign, chosen: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(sign.text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                if !sign.place.isEmpty {
                    Text(sign.place).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
        }
        .buttonStyle(PolkaChoiceRowStyle(chosen: chosen))
        .polkaSelected(chosen)
        .accessibilityHint(text["polkaPiece.signs.row.hint"])
        .help(text["polkaPiece.signs.row.hint"])
    }
}

extension PolkaPieceSession {
    /// «Помощь в чтении» wired to the piece. Once, from `wire`: the reference notes' names and the signs follow the place.
    func wireReadingHelp() {
        score.selectionModel.$selection.map { $0.map { [$0.onset, $0.end] } }.removeDuplicates().dropFirst()
            .sink { [weak self] _ in self?.score.readingFollowsPlace() }.store(in: &following)
    }
}
