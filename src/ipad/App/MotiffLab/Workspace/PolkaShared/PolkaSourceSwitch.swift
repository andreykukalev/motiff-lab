import SwiftUI

/// The open source of the piece and the notes made from it (kit rules, «Пара „PDF | Ноты“», 30.12; canvas B-75, PD-09, PS-12, PD-15, PD-16):
/// «PDF | Ноты», «Запись | Ноты», «Фото | Ноты», right after «Библиотека» and in one place on all of them. No notes yet: «Распознать»;
/// while they are read, how far that is, or «В очереди». With several sources a button of its own stands between them, a small grey
/// arrow: it only opens their list (PolkaSourceList), and «PDF» only shows the PDF. Notes that no source here has are the one button
/// «Ноты» with the arrow (B-124). In a third of the screen the pair is not in the bar: its rows are the first of «Ещё» (PolkaSourceNow).
struct PolkaSourcePair: View {
    @ObservedObject var materials: PolkaPieceMaterials
    /// The panel «Распознать ноты» is open.
    var asking = false
    /// Opens it, or closes it.
    var ask: () -> Void = {}
    /// The room at both sides of a word: less in half the screen (PD-09).
    var inset = PolkaRadius.lg
    @State private var listOpen = false

    var body: some View {
        if let source = materials.open {
            if source.kind == .notes {
                alone(source)
            } else {
                PolkaSourcePlate(name: materials.text["polkaPiece.source"]) {
                    original(source)
                    if materials.sources.count > 1 { arrow }
                    PolkaSourceNotesTab(materials: materials, source: source, asking: asking, ask: ask, inset: inset)
                }
                .fixedSize()
            }
        }
    }

    /// The source itself.
    private func original(_ source: PolkaPieceSource) -> some View {
        Button(action: materials.showOriginal) {
            PolkaSourceWord(materials.title(of: source)).padding(.horizontal, inset)
        }
        .buttonStyle(PolkaPlateStyle(chosen: !materials.onNotes, cornerRadius: PolkaRadius.lg))
        .polkaSourceOpen(!materials.onNotes, materials.text)
        .accessibilityIdentifier(source.sideIdentifier)
    }

    /// The way to the other sources, the same while their list is open, but turned up.
    private var arrow: some View {
        Button(action: openList) {
            arrowSign.frame(width: PolkaSize.touchMin, height: PolkaSize.control)
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.lg))
        .accessibilityLabel(materials.text["polkaPiece.source.other"])
        .accessibilityIdentifier("ml-sources")
        .help(materials.text["polkaPiece.source.other"])
        .polkaPopover(isPresented: $listOpen) { PolkaSourceList(materials: materials) { listOpen = false } }
    }

    /// Notes with no other side: the word and the arrow both open the list.
    private func alone(_ source: PolkaPieceSource) -> some View {
        let title = materials.title(of: source)
        return Button(action: openList) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaSourceWord(title)
                arrowSign
            }
            .padding(.horizontal, inset)
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.lg))
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .fixedSize()
        .accessibilityLabel(materials.text.format("polkaPiece.source.folded", title))
        .accessibilityInputLabels([title])
        .accessibilityIdentifier("ml-sources")
        .polkaPopover(isPresented: $listOpen) { PolkaSourceList(materials: materials) { listOpen = false } }
    }

    private var arrowSign: some View {
        PolkaIcon(listOpen ? .up : .down, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
    }

    private func openList() {
        PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
        listOpen = true
    }
}

/// A word of the pair, as high as its button.
private struct PolkaSourceWord: View {
    let word: String

    init(_ word: String) { self.word = word }

    var body: some View {
        Text(word).polkaText(PolkaType.label).monospacedDigit().lineLimit(1).frame(minHeight: PolkaSize.control)
    }
}

/// The notes of the open source: «Ноты», open where they are; «Распознать» while there are none, amber with its panel open, pale but
/// pressed all the same where they cannot be got, to say why; or how far their reading is, with what may be done meanwhile
/// and «Остановить» behind it (PD-16). A recording's «Распознать» opens the two ways its screen gives (`polkaRecordingWays`, ZV-38).
struct PolkaSourceNotesTab: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let source: PolkaPieceSource
    let asking: Bool
    let ask: () -> Void
    let inset: CGFloat
    @State private var open = false
    @Environment(\.polkaRecordingWays) private var ways

    var body: some View {
        let notes = materials.notes(of: source)
        Button { press(notes) } label: { label(notes) }
            .buttonStyle(PolkaPlateStyle(chosen: materials.onNotes, cornerRadius: PolkaRadius.lg))
            .polkaAmber(asking || open, cornerRadius: PolkaRadius.lg)
            .polkaSourceOpen(materials.onNotes, materials.text)
            .accessibilityLabel(spoken(notes))
            .accessibilityHint(materials.why(source) ?? "")
            .accessibilityIdentifier("ml-source-notes")
            .polkaPopover(isPresented: $open) {
                if notes == .none, let ways {
                    ways { open = false }
                } else {
                    said
                }
            }
            // Read to the end, or stopped: there is nothing more to tell.
            .onChange(of: notes) { before, now in
                if before.isComing && now.isComing { return }
                open = false
            }
    }

    /// How far the notes are, or why there are none.
    private var said: some View {
        Group {
            if let progress = PolkaPdfNotesProgress(materials, source) {
                progress
            } else if let why = materials.why(source) {
                Text(why).polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(PolkaSpace.sm)
        .frame(width: PolkaPdfMeasure.notesPopover, alignment: .leading)
    }

    private func press(_ notes: PolkaPieceMaterials.Notes) {
        switch notes {
        case .main, .ready, .others: materials.showNotes(of: source)
        case .none where materials.readings.closesStretch != nil: break
        case .none where ways != nil: open = true
        case .none, .refused: ask()
        case .queued, .reading, .away: open = true
        }
    }

    @ViewBuilder private func label(_ notes: PolkaPieceMaterials.Notes) -> some View {
        let text = materials.text
        Group {
            switch notes {
            case .main, .ready, .others:
                PolkaSourceWord(text["polkaPiece.materials.notes"])
            case .none:
                PolkaSourceWord(text[materials.readings.closesStretch == nil ? "polkaPiece.source.recognise" : "polkaPiece.materials.notes"])
            case .refused, .away:
                PolkaSourceWord(text["polkaPiece.source.recognise"]).foregroundStyle(PolkaColor.nodata)
            case .queued:
                PolkaSourceWord(text["polkaPdf.notes.queued"])
            case .reading(let page, let count):
                HStack(spacing: PolkaSpace.sm) {
                    PolkaPdfNotesRing(done: Double(page) / Double(max(count, 1)))
                    PolkaSourceWord(count > 1 ? text.format("polkaPdf.notes.progress", String(page), String(count)) : text["polkaRecording.read.tab"])
                }
            }
        }
        .padding(.horizontal, inset)
    }

    private func spoken(_ notes: PolkaPieceMaterials.Notes) -> String {
        let text = materials.text
        switch notes {
        case .main, .ready, .others: return text["polkaPiece.materials.notes"]
        case .none where materials.readings.closesStretch != nil: return text["polkaPiece.materials.notes"]
        case .none, .away: return text["polkaPdf.notes.get"]
        case .refused: return text["polkaPiece.source.recognise.refused"]
        case .queued: return text["polkaPdf.notes.queued.spoken"]
        case .reading where source.kind == .recording: return materials.readings.words(text)
        case .reading(let page, let count): return text.format("polkaPdf.notes.progress.spoken", String(page), String(count))
        }
    }
}

private struct PolkaRecordingWaysKey: EnvironmentKey {
    static let defaultValue: ((_ close: @escaping () -> Void) -> AnyView)? = nil
}

extension EnvironmentValues {
    /// «Участок» and «Вся запись» of the recording on the screen, for its «Распознать»; nil on any other screen.
    var polkaRecordingWays: ((_ close: @escaping () -> Void) -> AnyView)? {
        get { self[PolkaRecordingWaysKey.self] }
        set { self[PolkaRecordingWaysKey.self] = newValue }
    }
}

/// The plate the two sides of a source stand on.
struct PolkaSourcePlate<Tabs: View>: View {
    let name: String
    @ViewBuilder let tabs: Tabs

    var body: some View {
        HStack(spacing: 0) { tabs }
            .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(name)
    }
}

private extension View {
    /// The side on the screen, for VoiceOver: «PDF, открыто».
    func polkaSourceOpen(_ open: Bool, _ text: UIText) -> some View {
        polkaSelected(open).accessibilityValue(open ? text["polkaPiece.source.open"] : "")
    }

    /// The amber of a button whose panel is open.
    func polkaAmber(_ on: Bool, cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return background(on ? PolkaColor.band : Color.clear, in: shape)
            .overlay { shape.strokeBorder(on ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.selectedBorder).allowsHitTesting(false) }
    }
}
