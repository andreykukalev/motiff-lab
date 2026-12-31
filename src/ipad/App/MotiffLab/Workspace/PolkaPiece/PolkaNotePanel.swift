import SwiftUI

/// «Заметка» (canvas B-67; behavior.md, 4.11.5): the open note's number and bars, its words, kept soon after they are typed, and the
/// piece's other notes, each of which opens in its place. «Готово» and × keep it, emptied it goes; «Удалить» takes it away. Which note is open and what
/// becomes of it is NoteDesk's. On a piece opened only to read the words are there to read.
struct PolkaNotePanel: View {
    let session: PolkaPieceSession
    @ObservedObject private var desk: NoteDesk
    /// Observed for the numbers and the other notes.
    @ObservedObject private var marks: MarksModel
    let layout: PolkaPiecePanelLayout
    @FocusState private var focused: Bool
    /// The field's words are about as high as the field from the first line on, so the stylus writes anywhere in it.
    private static let lines = Int(PolkaMarginMeasure.field / (2 * PolkaMarginMeasure.text))

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout) {
        self.session = session
        self.layout = layout
        marks = session.score.marksModel
        desk = session.score.marksModel.desk
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.note"], icon: .note, row: EmptyView(), text: text,
                            close: desk.close, left: desk.close) {
            if let draft = desk.draft {
                let notes = marks.marks.numbered(with: draft)
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    if let number = notes.first(where: { $0.id == draft.id ?? "" })?.number { about(draft, number) }
                    field(draft)
                    Text(text["polkaPiece.note.empty"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    others(notes.filter { $0.id != draft.id ?? "" })
                }
                .padding(.horizontal, PolkaSpace.lg)
                .padding(.vertical, PolkaSpace.md)
            }
        } footer: {
            PolkaDecisionButtons(refuse: PolkaAction(title: text["polkaPiece.note.delete"]) { if session.piece.triesChange() { desk.delete() } },
                                 accept: PolkaAction(title: text["polkaPiece.note.done"], perform: desk.close), refuseSign: .trash, id: "ml-note")
                .padding(.horizontal, PolkaSpace.lg)
                .padding(.vertical, PolkaSpace.md)
                .background(PolkaColor.paper)
                .overlay(alignment: .top) { PolkaRule() }
        }
        .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        // A new note opens to be written; a kept one to be read.
        .onChange(of: desk.draft?.opened, initial: true) { _, _ in
            let new = desk.draft.map { $0.id == nil } ?? false
            Task { focused = new }
        }
    }

    /// The note's bars, as the piece's beats stand now.
    private func address(of span: Range<Double>) -> BarSpan {
        let player = session.player, first = player.barNumber(at: span.lowerBound) ?? 0
        return player.barBeats.address(of: span, bars: first...max(player.barNumber(at: span.upperBound - 1) ?? first, first))
    }

    private func about(_ draft: NoteDesk.Draft, _ number: Int) -> some View {
        let address = address(of: draft.span)
        return HStack(spacing: PolkaSpace.sm) {
            Text(String(number)).polkaText(PolkaType.appLabel.sized(PolkaType.labelSm.size)).foregroundStyle(PolkaColor.paper)
                .lineLimit(1)
                .frame(width: PolkaMarginMeasure.number, height: PolkaMarginMeasure.number)
                .background(PolkaColor.pencil, in: Circle())
            Text(address.text).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaPiece.note.spoken", String(number), address.words(text)))
        .accessibilityAddTraits(.isHeader)
    }

    private func field(_ draft: NoteDesk.Draft) -> some View {
        TextField(text["polkaPiece.note.field"], text: Binding(get: { desk.draft?.text ?? "" }, set: desk.write), prompt: Text(verbatim: ""), axis: .vertical)
            .lineLimit(Self.lines...)
            .polkaText(PolkaType.body.sized(PolkaMarginMeasure.text)).foregroundStyle(PolkaColor.ink)
            .focused($focused)
            .disabled(session.piece.readOnly)
            .padding(PolkaSpace.md)
            .frame(maxWidth: .infinity, minHeight: PolkaMarginMeasure.field, alignment: .topLeading)
            .polkaField(focused: focused)
            .overlay {
                if focused { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.selectedBorder).allowsHitTesting(false) }
            }
            .onTapGesture { focused = true }
            .id(draft.opened)
            .accessibilityLabel(text["polkaPiece.note.field"])
            .accessibilityIdentifier("ml-note-field")
    }

    @ViewBuilder private func others(_ notes: [NumberedNote]) -> some View {
        if !notes.isEmpty {
            PolkaPanelHeading(title: text["polkaPiece.note.others"])
            LazyVStack(spacing: 0) {
                ForEach(notes) { entry in
                    if entry != notes.first { PolkaRule(colour: PolkaColor.hair) }
                    row(entry.number, entry.note)
                }
            }
            .background(PolkaColor.paper)
            .clipShape(RoundedRectangle(cornerRadius: PolkaRadius.lg))
            .overlay { RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
        }
    }

    /// Another note: it opens in this one's place, its bars brought into view.
    private func row(_ number: Int, _ note: MarginNote) -> some View {
        Button {
            desk.open(note.id)
            Task { await session.score.reveal(note.onset) }
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.note, size: PolkaMeasure.iconSmall)
                    .frame(width: PolkaMarginMeasure.number, height: PolkaMarginMeasure.number)
                    .background(PolkaColor.surface3, in: Circle())
                Text(text.format("polkaPiece.note.row", String(number), MarksShelf.firstWords(note.text))).polkaText(PolkaType.label)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                PolkaIcon(.right, size: PolkaMeasure.iconSmall)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaMarginMeasure.row, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .accessibilityLabel([text.format("polkaPiece.note.spoken", String(number), note.addressSpoken), note.text].joined(separator: ": "))
        .accessibilityIdentifier("ml-note-other")
    }
}

/// The panel «Заметка» follows the open note (NoteDesk): one opened, or its sign touched again, brings it, with the panels put away too, the pencil's tool put away; closed, it goes; and with the panel closed or
/// another in its place the note is closed too, and so kept.
struct PolkaNoteOpens: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject private var desk: NoteDesk
    @Binding var open: PolkaOpenPanel

    init(session: PolkaPieceSession, open: Binding<PolkaOpenPanel>) {
        self.session = session
        desk = session.score.marksModel.desk
        _open = open
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: desk.draft?.opened) { _, opened in
                if opened == nil {
                    if open.kept == .note { open.shown = nil }
                } else {
                    PolkaPencil(session).take(nil)
                    open.shown = .note
                }
            }
            .onChange(of: desk.asked) { _, _ in session.tools.panels.bringBack() }
            .onChange(of: open.shown == .note) { _, shows in if !shows { desk.close() } }
    }
}

extension PolkaSessionNotice {
    /// What became of a note.
    static func of(_ told: NoteDesk.Told, _ text: UIText) -> PolkaSessionNotice {
        switch told {
        case .removed: PolkaSessionNotice(text: text["polkaPiece.note.gone"], offer: .putNoteBack)
        case .refused: PolkaSessionNotice(text: text["polkaPiece.note.refused"])
        }
    }
}
