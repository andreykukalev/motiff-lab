import SwiftUI

/// «Сейчас открыто», the first group of «Ещё» in a third of the screen (canvas SP-06, PD-09), where the top bar has room for the title
/// alone: the open source and its notes, then the other sources. A row does what the pair's button or the row of the list
/// of sources does (PolkaSourcePair, PolkaSourceList), and closes «Ещё».
struct PolkaSourceNow: View {
    @ObservedObject var materials: PolkaPieceMaterials
    /// Opens «Распознать ноты».
    let ask: () -> Void
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    /// A row: a source itself, or its notes.
    enum Row: Equatable, Identifiable {
        case original(PolkaPieceSource), notes(PolkaPieceSource)

        var id: String {
            switch self {
            case .original(let source): source.id
            case .notes(let source): source.id + "/notes"
            }
        }
    }

    var body: some View {
        let text = materials.text
        VStack(alignment: .leading, spacing: 0) {
            PolkaMoreHeading(words: text["polkaPiece.source.now"]).padding(.bottom, PolkaSpace.sm)
            ForEach(materials.nowRows) { row in
                PolkaRule()
                switch row {
                case .original(let source): original(source)
                case .notes(let source): notes(source)
                }
            }
        }
        .frame(width: min(PolkaSize.panelWidth, room ?? .infinity))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text.format("polkaPiece.source.folded", materials.shownTitle))
    }

    private func original(_ source: PolkaPieceSource) -> some View {
        let ours = source.id == materials.open?.id
        return item(materials.name(of: source), source.sign, open: ours && !materials.onNotes, else: materials.size(of: source),
                    word: "polkaPiece.source.open." + (source.kind == .recording ? "recording" : source.kind == .photos ? "photos" : "pdf")) {
            if ours { materials.showOriginal() } else { materials.choose(source) }
        }
        .accessibilityIdentifier(ours ? source.sideIdentifier : source.rowIdentifier)
    }

    @ViewBuilder private func notes(_ source: PolkaPieceSource) -> some View {
        let ours = source.id == materials.open?.id
        if let progress = PolkaPdfNotesProgress(materials, source) {
            progress.foregroundStyle(PolkaColor.ink).padding(PolkaSpace.sm)
        } else {
            let why = materials.why(source)
            item(materials.nowName(ofNotesOf: source), .note, open: ours && materials.onNotes,
                 else: materials.notes(of: source) == .refused ? materials.state(of: source) : nil, word: "polkaPiece.source.open.notes") {
                switch materials.notes(of: source) {
                case .none, .refused: ask()
                default: materials.showNotes(of: source)
                }
            }
            .polkaUnavailable(why)
            .accessibilityIdentifier(ours ? "ml-source-notes" : source.rowIdentifier)
            if let why {
                Text(why).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding([.horizontal, .bottom], PolkaSpace.sm)
                    .accessibilityHidden(true)
            }
        }
    }

    /// `word`: how the row says that what it is of is on the screen.
    private func item(_ title: String, _ sign: PolkaIconName, open: Bool, else size: String?, word: String, action: @escaping () -> Void) -> some View {
        let ending = open ? materials.text[word] : size
        return PolkaMoreItem(title: title, spoken: [title, ending].compactMap { $0 }.joined(separator: ", "), sign: .icon(sign), ending: ending,
                             close: close, action: action)
            .polkaSelected(open)
    }
}

extension PolkaPieceMaterials {
    /// The rows of «Сейчас открыто»: the open source with its notes, then the others.
    var nowRows: [PolkaSourceNow.Row] {
        guard let open else { return [] }
        let others = sources.filter { $0.id != open.id }.map { $0.kind == .notes ? PolkaSourceNow.Row.notes($0) : .original($0) }
        let own: [PolkaSourceNow.Row] = open.kind == .notes ? [.notes(open)] : [.original(open), .notes(open)]
        return own + others
    }

    /// The notes of `source` by their name, «Ноты из PDF»; what gets them where there are none, «Распознать».
    func nowName(ofNotesOf source: PolkaPieceSource) -> String {
        switch notes(of: source) {
        case .main: layers.notes.first { $0.id == layers.working }.map(name(of:)) ?? text["polkaPiece.materials.notes"]
        case .others: source.others.map(name(of:)) ?? text["polkaPiece.materials.notes"]
        case .ready: name(ofNotesFrom: "pdfRecognition")
        case .none, .refused, .away, .queued, .reading: text["polkaPiece.source.recognise"]
        }
    }
}

private struct PolkaSourceInMoreKey: EnvironmentKey {
    static var defaultValue: PolkaSourcePair? { nil }
}

extension EnvironmentValues {
    /// The pair the top bar has no room for: «Ещё» begins with it (PolkaPieceTopBar sets it).
    var polkaSourceInMore: PolkaSourcePair? {
        get { self[PolkaSourceInMoreKey.self] }
        set { self[PolkaSourceInMoreKey.self] = newValue }
    }
}
