import SwiftUI

/// «Материалы пьесы» (canvas B-76, B-124; brief 4.13.6 to 4.13.8): every PDF, photos and recording the piece has with the notes made from
/// it, and notes that stand alone, the main ones marked. A touch of a row opens it on the screen; «•••» renames it, takes it out of the
/// list of sources, makes notes the main ones or removes it (PolkaMaterialsKeeping), notes removed stand under the cards (PolkaRemovedNotes), and «Добавить материал» at the foot adds one.
/// In a window it leaves for what was opened (`polkaPanelLeave`).
struct PolkaMaterialsPanel: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    @Environment(\.polkaMaterialsKeeper) private var keeper

    var body: some View {
        let text = materials.text
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.more.materials"], icon: .layers, text: text, close: close) {
            VStack(spacing: PolkaSpace.sm) {
                ForEach(PolkaMaterialCard.all(materials.layers)) { PolkaMaterialCardView(materials: materials, card: $0, keeper: keeper) }
                if let keeper, !materials.layers.removedNotes.isEmpty { PolkaRemovedNotes(materials: materials, keeper: keeper) }
            }
            .accessibilityIdentifier("ml-materials-panel")
            // Of a piece that is only its recording they are not read before.
            .task { await materials.read() }
        } footer: {
            if let keeper { PolkaAddMaterial(materials: materials, keeper: keeper) }
        }
    }
}

/// «+ Добавить материал», with what can be added to this piece.
private struct PolkaAddMaterial: View {
    let materials: PolkaPieceMaterials
    let keeper: any PolkaMaterialsKeeping
    @State private var open = false

    var body: some View {
        let text = materials.text
        Button { open = true } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.plus, size: PolkaMeasure.iconMedium)
                Text(text["polkaMaterials.add"])
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main))
        .accessibilityIdentifier("ml-materials-add")
        .polkaPopover(isPresented: $open) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(materials.waysToAdd) { way in
                    PolkaMoreItem(title: text["polkaMaterials.add." + way.rawValue], sign: .icon(way.icon), close: { open = false }) {
                        keeper.add(way, to: materials)
                    }
                    .accessibilityIdentifier("ml-materials-add-" + way.rawValue)
                }
            }
            .frame(minWidth: PolkaMeasure.conversationMenu)
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(PolkaSpace.lg)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { PolkaRule() }
    }
}

extension PolkaPieceMaterials {
    /// A PDF where the piece has none; a recording, but to a piece that is only its recording, which shows that one alone.
    var waysToAdd: [PolkaMaterialWay] {
        let paper = layers.originals.contains { $0.isPages && !$0.isRemoved }
        return PolkaMaterialWay.allCases.filter { $0 == .pdf ? !paper : piece.recording == nil }
    }
}

/// A card: the original over the notes made from it, each its own row.
private struct PolkaMaterialCardView: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let card: PolkaMaterialCard
    let keeper: (any PolkaMaterialsKeeping)?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        VStack(spacing: 0) {
            if let original = card.original {
                PolkaOriginalRow(materials: materials, original: original, keeper: keeper)
                reading(of: original)
            }
            ForEach(card.notes) { notes in
                if card.original != nil { PolkaRule(colour: PolkaColor.hair) }
                PolkaMaterialNotesRow(materials: materials, notes: notes, alone: card.original == nil, keeper: keeper)
            }
        }
        .background(PolkaColor.paper, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
    }

    /// The notes of a PDF on their way: how far they are, and «Ход» with «Остановить» behind it.
    @ViewBuilder private func reading(of original: SourceLayers.Original) -> some View {
        if let source = materials.source(of: original), let progress = PolkaPdfNotesProgress(materials, source) {
            PolkaRule(colour: PolkaColor.hair)
            PolkaMaterialReading(words: materials.state(of: source), text: materials.text, progress: progress)
        }
    }
}

private struct PolkaMaterialReading: View {
    let words: String
    let text: UIText
    let progress: PolkaPdfNotesProgress
    @State private var open = false

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app).frame(maxWidth: .infinity, alignment: .leading)
            Button(text["polkaMaterials.progress"]) { open = true }
                .buttonStyle(.polka(.normal, place: .panel, sides: PolkaBarMeasure.statusGap))
                .polkaPopover(isPresented: $open) {
                    progress.foregroundStyle(PolkaColor.ink).padding(PolkaSpace.sm).frame(width: PolkaPdfMeasure.notesPopover, alignment: .leading)
                }
        }
        .padding(.leading, PolkaBarMeasure.materialNotesLead)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
    }
}

/// A material's row: what opens it, and «•••» with what can be done with it, where there is anything.
private struct PolkaMaterialRow<Tile: View, Mark: View, Items: View>: View {
    let title: String
    let line: String?
    var lead: CGFloat = PolkaSpace.md
    var least = PolkaBarMeasure.materialNotes
    let open: Bool
    /// Shows it on the screen; nil for one that shows nowhere.
    let show: (() -> Void)?
    let menu: String?
    @ViewBuilder let tile: Tile
    @ViewBuilder let mark: Mark
    @ViewBuilder let items: (_ close: @escaping () -> Void) -> Items
    @Environment(\.polkaPanelLeave) private var leave
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 0) {
            if let show {
                Button {
                    show()
                    leave?()
                } label: { words }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
                    .accessibilityElement(children: .combine)
                    .polkaSelected(open)
            } else {
                words.accessibilityElement(children: .combine)
            }
            if let menu { PolkaRowMenu(name: menu, of: title, items: items) }
        }
        .padding(.trailing, menu == nil ? 0 : PolkaSpace.xs)
    }

    private var words: some View {
        HStack(spacing: PolkaSpace.md) {
            tile
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                Text(title).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).foregroundStyle(PolkaColor.ink).lineLimit(2)
                if let line {
                    Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                }
                if typeSize.isAccessibilitySize { mark }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !typeSize.isAccessibilitySize { mark }
        }
        .multilineTextAlignment(.leading)
        .padding(.leading, lead)
        .padding(.trailing, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: least)
    }
}

/// The sign of a material on its tile.
private struct PolkaMaterialTile: View {
    let sign: PolkaIconName

    var body: some View {
        PolkaIcon(sign, size: PolkaMeasure.iconMedium)
            .frame(width: PolkaBarMeasure.sourceTile, height: PolkaBarMeasure.sourceTile)
            .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
    }
}

private struct PolkaOriginalRow: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let original: SourceLayers.Original
    let keeper: (any PolkaMaterialsKeeping)?

    var body: some View {
        let text = materials.text
        let source = materials.source(of: original)
        PolkaMaterialRow(title: original.shown, line: materials.line(of: original), least: PolkaBarMeasure.materialRow, open: materials.isOpen(original),
                         show: source.map { source in { materials.show(source) } }, menu: keeper == nil ? nil : text["polkaMaterials.more"]) {
            PolkaMaterialTile(sign: original.isRecording ? .wave : original.kind == "images" ? .camera : .pdf)
        } mark: {
            EmptyView()
        } items: { close in
            if let keeper {
                PolkaMaterialName(id: original.id, name: original.shown == original.fileName ? "" : original.shown, shown: original.shown, materials: materials, keeper: keeper, close: close)
                if original.isRecording, materials.mayTakeOut(original) {
                    PolkaMaterialListed(id: original.id, listed: !original.hidden, materials: materials, keeper: keeper)
                    PolkaMoreItem(title: text["polkaMaterials.recording.remove"], sign: .icon(.trash), danger: true, close: close) {
                        keeper.ask(.removeRecording(original), of: materials)
                    }
                    .accessibilityIdentifier("ml-material-remove")
                }
            }
        }
        .accessibilityIdentifier("ml-material-" + original.id)
    }
}

private extension PolkaPieceMaterials {
    /// The piece shows something else than this recording.
    func mayTakeOut(_ recording: SourceLayers.Original) -> Bool { piece.recording != recording.id }
}

private struct PolkaMaterialNotesRow: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let notes: SourceLayers.Notes
    /// They stand alone, in a card of their own.
    let alone: Bool
    let keeper: (any PolkaMaterialsKeeping)?

    var body: some View {
        let text = materials.text
        let source = materials.source(of: notes)
        PolkaMaterialRow(title: materials.name(of: notes), line: materials.line(of: notes),
                         lead: alone ? PolkaSpace.md : PolkaBarMeasure.materialNotesLead, least: alone ? PolkaBarMeasure.materialRow : PolkaBarMeasure.materialNotes,
                         open: materials.isOpen(notes), show: source.map { source in { materials.showNotes(of: source) } },
                         menu: keeper != nil && (notes.canMakeWorking || materials.mayRemove(notes)) ? text["polkaMaterials.notes.more"] : nil) {
            if alone { PolkaMaterialTile(sign: .note) }
        } mark: {
            if notes.isWorking { PolkaMainMark(text: text) }
        } items: { close in
            if let keeper, notes.canMakeWorking {
                PolkaMoreItem(title: text["polkaPiece.others.make"], sign: .icon(.check), close: close) { keeper.makeMain(notes, in: materials) }
                    .accessibilityIdentifier("ml-material-make-main")
                if alone { PolkaMaterialListed(id: notes.id, listed: !notes.hidden, materials: materials, keeper: keeper) }
                PolkaMaterialName(id: notes.id, name: notes.name ?? "", shown: materials.name(of: notes), materials: materials, keeper: keeper, close: close)
            }
            if let keeper, materials.mayRemove(notes) {
                PolkaMoreItem(title: text["polkaMaterials.notes.remove" + (notes.isWorking ? materials.onPhotos ? ".photos" : "" : "These")], sign: .icon(.trash), danger: true, close: close) {
                    keeper.ask(.removeNotes(notes), of: materials)
                }
                .accessibilityIdentifier("ml-material-remove-notes")
            }
        }
        .accessibilityIdentifier("ml-material-" + notes.id)
    }
}

/// «Переименовать» of a row's menu.
private struct PolkaMaterialName: View {
    let id: String
    let name: String
    let shown: String
    let materials: PolkaPieceMaterials
    let keeper: any PolkaMaterialsKeeping
    let close: () -> Void

    var body: some View {
        PolkaMoreItem(title: materials.text["polkaMaterials.rename"], sign: .icon(.text), close: close) {
            keeper.ask(.name(id: id, name: name, shown: shown), of: materials)
        }
        .accessibilityIdentifier("ml-material-rename")
    }
}

/// «В списке источников» of a row's menu, which stays open as it is turned.
private struct PolkaMaterialListed: View {
    let id: String
    let listed: Bool
    let materials: PolkaPieceMaterials
    let keeper: any PolkaMaterialsKeeping
    @State private var on: Bool

    init(id: String, listed: Bool, materials: PolkaPieceMaterials, keeper: any PolkaMaterialsKeeping) {
        (self.id, self.listed, self.materials, self.keeper) = (id, listed, materials, keeper)
        _on = State(initialValue: listed)
    }

    var body: some View {
        PolkaToggle(title: materials.text["polkaMaterials.listed"], isOn: Binding(get: { on }, set: { now in
            on = now
            keeper.list(id, now, in: materials)
        }))
        .padding(.horizontal, PolkaSpace.sm)
        .accessibilityIdentifier("ml-material-listed")
    }
}

/// «основные ноты» at the main notes' row, here and in the list of sources (B-75).
struct PolkaMainMark: View {
    let text: UIText

    var body: some View {
        Text(text["polkaPiece.source.main"]).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.paper)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaRadius.xs)
            .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
    }
}
