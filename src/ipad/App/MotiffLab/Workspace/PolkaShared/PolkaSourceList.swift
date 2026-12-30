import SwiftUI

/// The piece's sources (canvas B-75): each with its size and what notes it has, the one with the main notes marked, the open one
/// ticked. Another one chosen opens on the side open now, at the same bar, and itself where it has no main notes
/// (`PolkaPieceMaterials.choose`). In a narrow window both sides of the open source stand over them (`sides`; PD-09, PD-10).
struct PolkaSourceList: View {
    /// The open source's two sides, with its «Распознать».
    struct Sides {
        let asking: Bool
        let ask: () -> Void
    }

    @ObservedObject var materials: PolkaPieceMaterials
    var sides: Sides?
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let text = materials.text
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            if let sides, let source = materials.open, source.kind != .notes { both(sides, of: source) }
            if materials.sources.count > 1 {
                PolkaMoreHeading(words: text["polkaPiece.source.list"])
                VStack(spacing: 0) {
                    ForEach(materials.sources) { source in
                        PolkaSourceRow(materials: materials, source: source) {
                            close()
                            materials.choose(source)
                        }
                    }
                }
            }
        }
        .frame(width: min(PolkaBarMeasure.sourceList - 2 * PolkaSpace.sm, room ?? .infinity))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.source.list"])
    }

    @ViewBuilder private func both(_ sides: Sides, of source: PolkaPieceSource) -> some View {
        PolkaSourcePlate(name: materials.text["polkaPiece.source"]) {
            Button {
                close()
                materials.showOriginal()
            } label: {
                Text(materials.title(of: source)).polkaText(PolkaType.label).lineLimit(1)
                    .padding(.horizontal, PolkaRadius.lg)
                    .frame(minHeight: PolkaSize.control)
            }
            .buttonStyle(PolkaPlateStyle(chosen: materials.on != .notes, cornerRadius: PolkaRadius.lg))
            .polkaSelected(materials.on != .notes)
            .accessibilityIdentifier(source.sideIdentifier)
            PolkaSourceNotesTab(materials: materials, source: source, asking: sides.asking, ask: {
                close()
                sides.ask()
            }, told: false)
        }
        // The notes chosen here: they are on the screen, and the list has nothing over them.
        .onChange(of: materials.on) { _, _ in close() }
        if case .reading(let page, let count) = materials.notes(of: source) {
            PolkaPdfNotesProgress(page: page, count: count, text: materials.text, stop: materials.stopReading)
                .foregroundStyle(PolkaColor.ink)
                .padding(PolkaSpace.sm)
        } else if let why = materials.why(source) {
            Text(why).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, PolkaSpace.sm)
        }
    }
}

extension PolkaPieceSource {
    /// Its own side for the UI tests.
    var sideIdentifier: String { kind == .recording ? "ml-source-recording" : "ml-source-pdf" }
}

/// A source of the list: its sign, its name, its size, the state of its notes, and the mark of the main notes.
private struct PolkaSourceRow: View {
    @ObservedObject var materials: PolkaPieceMaterials
    let source: PolkaPieceSource
    let choose: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var open: Bool { materials.open?.id == source.id }

    var body: some View {
        Button(action: choose) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(sign, size: PolkaMeasure.iconMedium)
                    .frame(width: PolkaBarMeasure.sourceTile, height: PolkaBarMeasure.sourceTile)
                    .background(open ? PolkaColor.paper : PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                VStack(alignment: .leading, spacing: PolkaBarMeasure.sourceLineGap) {
                    words
                    if source.main, typeSize.isAccessibilitySize { mark }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if source.main, !typeSize.isAccessibilitySize { mark }
                if open { PolkaIcon(.check, size: PolkaMeasure.iconMedium) }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, PolkaSpace.md)
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaBarMeasure.sourceRow)
            .background(open ? PolkaColor.surface3 : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .combine)
        .polkaSelected(open)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private var words: some View {
        Text(materials.name(of: source)).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).foregroundStyle(PolkaColor.ink)
            .lineLimit(2)
        if let size = materials.size(of: source) {
            Text(size).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        }
        Text(materials.state(of: source)).polkaText(PolkaType.caption).foregroundStyle(stateInk)
        if case .reading(let page, let count) = materials.notes(of: source) {
            Capsule().fill(PolkaColor.line)
                .overlay(alignment: .leading) {
                    Capsule().fill(PolkaColor.app)
                        .frame(width: PolkaBarMeasure.sourceDoneWidth * min(Double(page) / Double(max(count, 1)), 1))
                }
                .frame(width: PolkaBarMeasure.sourceDoneWidth, height: PolkaBarMeasure.sourceDoneHeight)
                .accessibilityHidden(true)
        }
    }

    private var mark: some View {
        Text(materials.text["polkaPiece.source.main"]).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.paper)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaRadius.xs)
            .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
    }

    private var stateInk: Color {
        switch materials.notes(of: source) {
        case .reading: PolkaColor.app
        case .main where materials.doubtful() > 0: PolkaColor.brassText
        default: PolkaColor.textMuted
        }
    }

    private var sign: PolkaIconName {
        switch source.kind {
        case .pdf: .pdf
        case .photos: .camera
        case .recording: .wave
        case .notes: .note
        }
    }

    private var identifier: String {
        switch source.kind {
        case .pdf, .photos: "ml-source-row-pdf"
        case .recording: "ml-source-row-recording"
        case .notes: "ml-source-row-notes"
        }
    }
}
