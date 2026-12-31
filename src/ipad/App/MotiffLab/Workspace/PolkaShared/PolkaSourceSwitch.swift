import SwiftUI

/// The open source of the piece and the notes made from it (kit rules, «Пара „PDF | Ноты“», 29.12; canvas B-75, PS-12, PD-15, PD-16):
/// «PDF | Ноты», «Запись | Ноты», «Фото | Ноты», right after «Библиотека» and in one place on all of them. No notes yet: «Распознать»;
/// while they are read, how far that is, or «В очереди». With several sources an arrow inside the first button opens their list (PolkaSourceList).
/// `folded`, in a narrow window (PD-09, B-124), it is one button with the name of the side open, whose list has both sides.
struct PolkaSourcePair: View {
    @ObservedObject var materials: PolkaPieceMaterials
    var folded = false
    /// The panel «Распознать ноты» is open.
    var asking = false
    /// Opens it, or closes it.
    var ask: () -> Void = {}
    @State private var listOpen = false

    var body: some View {
        if let source = materials.open {
            if folded || source.kind == .notes {
                PolkaSourceButton(materials: materials, asking: asking, ask: ask) { chosen in
                    HStack(spacing: PolkaSpace.sm) {
                        Text(chosen).polkaText(PolkaType.label).lineLimit(1).fixedSize()
                        PolkaIcon(.down, size: PolkaMeasure.iconSmall)
                    }
                    .padding(.horizontal, PolkaSpace.md)
                    .frame(height: PolkaSize.control)
                }
            } else {
                PolkaSourcePlate(name: materials.text["polkaPiece.source"]) {
                    original(source)
                    PolkaSourceNotesTab(materials: materials, source: source, asking: asking, ask: ask)
                }
                .fixedSize()
            }
        }
    }

    /// The source itself, with the arrow to the others.
    private func original(_ source: PolkaPieceSource) -> some View {
        let several = materials.sources.count > 1
        let chosen = !materials.onNotes
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return HStack(spacing: 0) {
            Button(action: materials.showOriginal) {
                PolkaSourceWord(materials.title(of: source)).padding(.trailing, several ? PolkaSpace.xxs : PolkaRadius.lg)
            }
            .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.lg))
            .polkaSelected(chosen)
            .accessibilityIdentifier(source.sideIdentifier)
            if several { arrow }
        }
        .background(chosen ? PolkaColor.paper : Color.clear, in: shape)
        .overlay { shape.strokeBorder(chosen ? PolkaColor.ink : Color.clear, lineWidth: PolkaMeasure.selectedBorder).allowsHitTesting(false) }
    }

    private var arrow: some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            listOpen = true
        } label: {
            PolkaIcon(.down, size: PolkaMeasure.iconSmall).frame(width: PolkaBarMeasure.sourceArrow, height: PolkaSize.controlCompact)
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.md))
        .polkaAmber(listOpen, cornerRadius: PolkaRadius.md)
        .padding(.trailing, PolkaMeasure.selectedBorder)
        .accessibilityLabel(materials.text["polkaPiece.source.other"])
        .accessibilityIdentifier("ml-sources")
        .help(materials.text["polkaPiece.source.other"])
        .polkaPopover(isPresented: $listOpen) { PolkaSourceList(materials: materials) { listOpen = false } }
    }
}

/// A word of the pair in its button's room, but for the room at its end.
private struct PolkaSourceWord: View {
    let word: String

    init(_ word: String) { self.word = word }

    var body: some View {
        Text(word).polkaText(PolkaType.label).monospacedDigit().lineLimit(1)
            .padding(.leading, PolkaRadius.lg)
            .frame(minHeight: PolkaSize.control)
    }
}

/// The one button of a narrow window, as `label` draws it with the name of the side open; it opens the list with both sides.
struct PolkaSourceButton<Label: View>: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let asking: Bool
    let ask: () -> Void
    /// The piece's title, where the button holds it too (PD-10).
    var title: String?
    @ViewBuilder let label: (_ shown: String) -> Label
    @State private var listOpen = false

    var body: some View {
        let text = materials.text
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            listOpen = true
        } label: {
            label(materials.shownTitle)
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.lg))
        .polkaAmber(listOpen, cornerRadius: PolkaRadius.lg)
        .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .accessibilityLabel([title, text.format("polkaPiece.source.folded", materials.shownTitle)].compactMap { $0 }.joined(separator: ". "))
        .accessibilityInputLabels([materials.shownTitle])
        .accessibilityIdentifier("ml-sources")
        .polkaPopover(isPresented: $listOpen) {
            PolkaSourceList(materials: materials, sides: PolkaSourceList.Sides(asking: asking, ask: ask)) { listOpen = false }
        }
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
    /// In the list of a narrow window: what the tab has to tell is told there, under it.
    var told = true
    @State private var open = false
    @Environment(\.polkaRecordingWays) private var ways

    var body: some View {
        let notes = materials.notes(of: source)
        Button { press(notes) } label: { label(notes) }
            .buttonStyle(PolkaPlateStyle(chosen: materials.onNotes, cornerRadius: PolkaRadius.lg))
            .polkaAmber(asking || open, cornerRadius: PolkaRadius.lg)
            .polkaSelected(materials.onNotes)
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
        case .none where told && ways != nil: open = true
        case .none, .refused: ask()
        case .queued, .reading, .away: if told { open = true }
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
                HStack(spacing: 0) {
                    PolkaPdfNotesRing(done: Double(page) / Double(max(count, 1))).padding(.leading, PolkaRadius.lg)
                    PolkaSourceWord(count > 1 ? text.format("polkaPdf.notes.progress", String(page), String(count)) : text["polkaRecording.read.tab"]).padding(.leading, PolkaSpace.sm - PolkaRadius.lg)
                }
            }
        }
        .padding(.trailing, PolkaRadius.lg)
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
    /// The amber of a button whose list or panel is open.
    func polkaAmber(_ on: Bool, cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return background(on ? PolkaColor.band : Color.clear, in: shape)
            .overlay { shape.strokeBorder(on ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.selectedBorder).allowsHitTesting(false) }
    }
}
