import SwiftUI

/// «Названия | Пальцы | Знаки» (canvas IN-28 to IN-31), the row under the header of «Помощь в чтении»: each is a panel of its own
/// in the same frame, and one is in the notes at a time (`ReadingHelpModel.help`).
struct PolkaHelpSegments: View {
    /// The panel open, one of the three.
    let open: PolkaPieceScreen.Panel
    let text: UIText
    let show: (PolkaPieceScreen.Panel) -> Void

    /// The three as the row has them, each with the key of its word.
    nonisolated static let helps: [(panel: PolkaPieceScreen.Panel, key: String)] = [
        (.reading, "polkaPiece.reading.names"), (.fingering, "polkaPiece.reading.fingers"), (.signs, "polkaPiece.reading.signs"),
    ]

    var body: some View {
        PolkaSegments(name: text["polkaPiece.reading"], options: Self.helps.map { PolkaOption(value: $0.panel, title: text[$0.key]) },
                      selection: Binding(get: { open }, set: { if $0 != open { show($0) } }))
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaSpace.sm)
            .background(PolkaColor.paper)
            .overlay(alignment: .bottom) { PolkaRule() }
            .accessibilityIdentifier("ml-reading-helps")
    }
}

/// «Названия» (canvas IN-28): whether the notes' names stand in the notes, which stays as the panel closes; by all the notes
/// or by the few music-core picks to steer by; and how notes are named, the choice for all the app (`NoteNaming`). The
/// names are the chosen place's, the piece's with no place chosen, so nothing here waits for one.
struct PolkaNamesPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var reading: ReadingHelpModel
    let layout: PolkaPiecePanelLayout
    let helps: PolkaHelpSegments
    let close: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, helps: PolkaHelpSegments, close: @escaping () -> Void) {
        self.session = session
        reading = session.score.reading.model
        self.layout = layout
        self.helps = helps
        self.close = close
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, row: helps, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaCard {
                    PolkaToggle(title: text["polkaPiece.reading.names.show"], detail: text["polkaPiece.reading.names.show.detail"],
                                isOn: Binding(get: { reading.namesOn }, set: { session.score.reading.showNames($0) }))
                        .accessibilityIdentifier("ml-reading-names")
                }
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
            .accessibilityIdentifier("ml-reading-panel")
        } footer: {
            EmptyView()
        }
        .onAppear { session.score.reading.turn(to: .names) }
    }
}

/// «Знаки» (canvas IN-31; brief 4.5.7): the signs drawn in the chosen place's bars, as music-core lists them in the order they
/// first appear (`understand`'s "signs"), each with its picture out of these notes, its name and what it means. A row chosen
/// frames its sign in the notes and brings it into view, chosen again lets it go; a sign touched in the notes chooses its row.
/// The one chosen is remembered as the panel closes. Read off the main thread: the panel's first frame does not wait for it.
struct PolkaSignsPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    let layout: PolkaPiecePanelLayout
    let helps: PolkaHelpSegments
    let close: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, helps: PolkaHelpSegments, close: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading.model
        self.layout = layout
        self.helps = helps
        self.close = close
    }

    private var text: UIText { session.text }

    var body: some View {
        let place = selection.selection
        ScrollViewReader { scroll in
            PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, row: helps, text: text, close: close) {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    if place == nil {
                        PolkaNoPlaceLine(session: session)
                    } else if let signs = reading.signs {
                        if signs.isEmpty { PolkaMissingLine(words: text["polkaPiece.signs.none"]) } else { rows(signs) }
                    }
                }
                .accessibilityIdentifier("ml-signs-panel")
            } footer: {
                EmptyView()
            }
            .onChange(of: reading.chosenSign) { _, chosen in
                if let chosen, reading.touchedAt != nil { scroll.scrollTo(chosen, anchor: .center) }
            }
        }
        .onAppear { session.score.reading.turn(to: .signs) }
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
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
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
