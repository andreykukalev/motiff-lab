import SwiftUI

/// «Взять в черновик» (canvas B-28; brief 4.10.1), opened from its card of «Инструменты»: what of the chosen place is taken, both hands, one of
/// them or the melody, as far as the place has them, whether the piece's recording lies beside (PolkaDraftTakeRecording), and the draft's name, which is the place's own
/// until the musician writes another. The button at the foot makes the draft and its sheet opens over the notes.
struct PolkaDraftTakePanel: View {
    @ObservedObject var drafts: PolkaDrafts
    /// The piece the place is chosen in.
    let piece: Int32
    @ObservedObject var selection: SelectionModel
    /// The place as the panel's header names it.
    let place: PolkaPanelPlace?
    let text: UIText
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    @State private var part = "all"
    /// What of the place there is to take; nil before music-core said.
    @State private var parts: [String]?
    /// Why nothing of it can be taken.
    @State private var nothing: String?
    /// The name the musician wrote; nil while it is the place's.
    @State private var written: String?
    @State private var recordings: [SourceLayers.Original] = []
    @State private var beside = PolkaDraftTakeRecording.Choice()
    /// The draft is being made: a second touch makes no other.
    @State private var making = false
    @FocusState private var typing: Bool

    /// All there may be, in the order of the hands on the canvas.
    private static let every = ["all", "right", "left", "melody"]

    private var span: Range<Double>? { selection.selection.map { $0.onset..<$0.end } }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaDraft.take"], icon: .draft, place: place, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaPanelHeading(title: text["polkaDraft.what"])
                tiles
                name
                PolkaDraftTakeRecording(recordings: recordings, choice: $beside, text: text)
                if let why = nothing ?? drafts.refused { PolkaMissingLine(words: why) }
            }
        } footer: {
            Button(action: take) {
                Label { Text(text["polkaDraft.take"]) } icon: { PolkaIcon(.draft, size: PolkaMeasure.iconMedium) }.frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.main, place: .panel))
            .disabled(span == nil || nothing != nil || making)
            .accessibilityIdentifier("ml-draft-take")
        }
        .task(id: span) { await ask() }
        .task {
            recordings = await drafts.recordings()
            beside.original = recordings.first?.id ?? ""
        }
        .onChange(of: span) { written = nil }
    }

    /// In one row, two to a row or one where their words need more: none is cut.
    private var tiles: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaToolMeasure.chordGap) { buttons }
            // Two of them as wide as their words need, unlike a grid's, which would hide that they do not fit.
            Grid(horizontalSpacing: PolkaToolMeasure.chordGap, verticalSpacing: PolkaToolMeasure.chordGap) {
                let all = parts ?? Self.every
                ForEach(Array(stride(from: 0, to: all.count, by: 2)), id: \.self) { first in
                    GridRow { buttons(all[first..<min(first + 2, all.count)]) }
                }
            }
            VStack(spacing: PolkaToolMeasure.chordGap) { buttons }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaDraft.what"])
    }

    private var buttons: some View { buttons((parts ?? Self.every)[...]) }

    private func buttons(_ parts: ArraySlice<String>) -> some View {
        ForEach(parts, id: \.self) { one in
            Button { part = one } label: {
                VStack(spacing: PolkaSpace.xs) {
                    PolkaDraftPartSign(part: one)
                    Text(text["polkaDraft.part." + one]).polkaText(PolkaType.labelSm).fixedSize()
                }
                .padding(.horizontal, PolkaSpace.xs)
                .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.takePart)
            }
            .buttonStyle(PolkaFaceStyle(on: part == one))
            .polkaSelected(part == one)
        }
    }

    private var name: some View {
        PolkaLabelledField(label: text["polkaDraft.name"], focused: typing) {
            TextField("", text: Binding(get: { written ?? place?.name ?? "" }, set: { written = $0 }))
                .focused($typing)
                .submitLabel(.done)
                .accessibilityLabel(text["polkaDraft.name"])
                .padding(.trailing, PolkaFormMeasure.inset)
        }
    }

    /// What the place has to take: a hand it has no notes of is not offered.
    private func ask() async {
        guard let span else { return }
        let asked = await PieceCore(piece: piece).draftSheet(facadeRequest(["span": ["onset": Int(span.lowerBound), "end": Int(span.upperBound)], "part": "all"]))
        guard !Task.isCancelled else { return }
        parts = asked.value?.parts
        nothing = asked.value == nil ? asked.message ?? text["polkaDraft.unread"] : nil
        if let parts, !parts.contains(part), let first = parts.first { part = first }
    }

    private func take() {
        guard let span, !making else { return }
        typing = false
        making = true
        let name = written.flatMap { $0.allSatisfy(\.isWhitespace) ? nil : $0 } ?? place?.name ?? ""
        Task {
            if await drafts.take(part, of: span, named: name, beside: beside.taken) { close() }
            making = false
        }
    }
}

/// The hands a part of the place is of, as the shelf has them, or a note for the melody.
private struct PolkaDraftPartSign: View {
    let part: String

    var body: some View {
        HStack(spacing: PolkaSpace.xxs) {
            if part == "all" || part == "left" { PolkaIcon(.hand, size: PolkaMeasure.iconMedium).scaleEffect(x: -1) }
            if part == "all" || part == "right" { PolkaIcon(.hand, size: PolkaMeasure.iconMedium) }
            if part == "melody" { PolkaIcon(.note, size: PolkaMeasure.iconMedium) }
        }
        .accessibilityHidden(true)
    }
}
