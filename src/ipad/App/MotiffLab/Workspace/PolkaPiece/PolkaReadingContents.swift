import SwiftUI

/// What «Помощь в чтении» holds in its card of «Инструменты» (canvas IN-28 to IN-31): «Названия | Пальцы | Знаки», one in the notes at a time
/// (`ReadingHelpModel.help`, told by PolkaToolsGoOn), and what the one chosen is set by.
struct PolkaReadingContents: View {
    let session: PolkaPieceSession
    @ObservedObject var cards: PolkaToolCards
    /// Of the panel the card scrolls in: a sign or a note touched in the notes brings its row into view.
    let scroll: ScrollViewProxy

    var body: some View {
        let text = session.text
        VStack(alignment: .leading, spacing: 0) {
            PolkaSegments(name: text["polkaPiece.reading"], options: [
                PolkaOption(value: ReadingHelp.names, title: text["polkaPiece.reading.names"]),
                PolkaOption(value: ReadingHelp.fingers, title: text["polkaPiece.reading.fingers"]),
                PolkaOption(value: ReadingHelp.signs, title: text["polkaPiece.reading.signs"]),
            ], selection: $cards.help)
                .environment(\.polkaWindowTones, true)
                .accessibilityIdentifier("ml-reading-helps")
                .polkaToolRow()
            switch cards.help {
            case .names: PolkaNamesHelp(session: session)
            case .fingers: PolkaFingersHelp(session: session, scroll: scroll)
            case .signs: PolkaSignsHelp(session: session, scroll: scroll)
            }
        }
    }
}

/// «Названия» (canvas IN-28): whether the notes' names stand in the notes, which stays as the panel closes; by all the notes
/// or by the few music-core picks to steer by; and how notes are named, the choice for all the app (`NoteNaming`). While
/// they stand there, a switch says of what notes: the musician's place or the piece (PolkaWhereShown).
struct PolkaNamesHelp: View {
    let session: PolkaPieceSession
    @ObservedObject var reading: ReadingHelpModel
    @ObservedObject var selection: SelectionModel

    init(session: PolkaPieceSession) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading.model
    }

    private var text: UIText { session.text }

    /// Which notes are named.
    private var detail: String {
        let ofPlace = reading.namesAt.stretch(hasPlace: selection.chosen != nil) == .chosen
        return "polkaPiece.reading.names.\(reading.onlyAnchors ? "anchors" : "all").\(ofPlace ? "place" : "piece")"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaToggle(title: text["polkaPiece.reading.names.show"], detail: text[detail],
                        isOn: Binding(get: { reading.namesOn }, set: { session.score.reading.showNames($0) }))
                .accessibilityIdentifier("ml-reading-names")
            if reading.namesOn {
                PolkaWhereShown(session: session, shown: reading.namesAt, identifier: "ml-reading-where") { session.score.reading.showNames(at: $0) }
            }
        }
        .polkaToolRow()
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaMoreHeading(words: text["polkaPiece.reading.which"])
            PolkaSegments(name: text["polkaPiece.reading.which"],
                          options: [PolkaOption(value: false, title: text["polkaPiece.reading.which.all"]),
                                    PolkaOption(value: true, title: text["polkaPiece.reading.which.anchors"])],
                          selection: Binding(get: { reading.onlyAnchors }, set: { session.score.reading.name(onlyAnchors: $0) }))
                .accessibilityIdentifier("ml-reading-which")
            Text(text["polkaPiece.reading.which.detail"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            PolkaMoreHeading(words: text["polkaPiece.reading.naming"])
            PolkaNamingSegments(name: text["polkaPiece.reading.naming"], text: text)
        }
        .padding(.vertical, PolkaSpace.xs)
        .polkaToolRow()
    }
}

/// «Знаки» (canvas IN-31; brief 4.5.7): the signs drawn in the chosen place's bars, as music-core lists them in the order they
/// first appear (`understand`'s "signs"), each with its picture out of these notes, its name and what it means. A row chosen
/// frames its sign in the notes and brings it into view, chosen again lets it go; a sign touched in the notes chooses its row.
/// The one chosen is remembered as the panel closes. Read off the main thread: the card opens without waiting for it.
struct PolkaSignsHelp: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    let scroll: ScrollViewProxy

    init(session: PolkaPieceSession, scroll: ScrollViewProxy) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading.model
        self.scroll = scroll
    }

    private var text: UIText { session.text }

    var body: some View {
        let place = selection.selection
        Group {
            if place == nil {
                PolkaNoPlaceLine(session: session)
            } else if let signs = reading.signs {
                if signs.isEmpty { PolkaMissingLine(words: text["polkaPiece.signs.none"]) } else { rows(signs) }
            } else {
                Color.clear.frame(height: PolkaSize.lineWidth)
            }
        }
        .polkaToolRow()
        .onChange(of: reading.touches) { if let touched = reading.chosenSign { scroll.scrollTo(touched, anchor: .center) } }
        .task(id: place.map { [$0.onset, $0.end] }) { await session.score.reading.readSigns() }
    }

    private func rows(_ signs: [Understanding.Sign]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(signs.enumerated()), id: \.offset) { index, sign in
                if index > 0 { PolkaRule(colour: PolkaColor.hair) }
                PolkaSignRow(sign: sign, picture: reading.pictures.indices.contains(index) ? reading.pictures[index] : nil,
                             chosen: reading.chosenSign == index, hint: text["polkaPiece.signs.row.hint"]) {
                    session.score.reading.chooseSign(index)
                }
                .id(index)
            }
        }
    }
}

/// A sign in the list of «Знаки»: its picture at the left, its name with its meaning under it; chosen, in the frame it has in the
/// notes. VoiceOver reads where it stands too.
struct PolkaSignRow: View {
    let sign: Understanding.Sign
    let picture: UIImage?
    let chosen: Bool
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                Group {
                    if let picture {
                        Image(uiImage: picture).renderingMode(.template).foregroundStyle(PolkaColor.ink)
                    } else {
                        Color.clear
                    }
                }
                .frame(width: PolkaHelpMeasure.pictureWidth, height: PolkaHelpMeasure.pictureHeight)
                PolkaTitleAndDetail(title: sign.name, detail: sign.detail.isEmpty ? nil : sign.detail)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.xs)
        }
        .buttonStyle(PolkaSignRowStyle(chosen: chosen))
        .polkaSelected(chosen)
        .accessibilityLabel(Self.said(sign))
        .accessibilityHint(hint)
        .help(hint)
    }

    /// «Размер 3/8. В такте три восьмые. такт 1».
    nonisolated static func said(_ sign: Understanding.Sign) -> String {
        [sign.name, sign.detail, sign.place].filter { !$0.isEmpty }.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }.joined(separator: ". ")
    }
}

/// The row's looks: pressed, a fill; chosen, the sign's own frame in the notes (canvas IN-31, `app`).
struct PolkaSignRowStyle: PolkaPressable {
    let chosen: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label
            .background(state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.app : Color.clear, lineWidth: PolkaMeasure.selectedBorder) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}
