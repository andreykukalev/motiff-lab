import SwiftUI

/// The recording notes' part of ⓘ's list (v1.8 з-6, decision record 0037; the 1.8 plan, «Что видит игрок»): for working
/// notes heard in a recording, music-core's `frame`: the line of honesty (with «Опора удалена…»), the grey notes' line,
/// «Такты и ритм» by the piece's Notes or by the recording, the Notes to take them from, and the metre, tempo and pickup
/// the player entered. A change goes to `SourcesController.writeFrame`, which writes the notes again and opens the piece
/// again; what shows is only what music-core answered. Nothing shows for notes not heard.
struct RecordingFrameInfo: View {
    @ObservedObject var sources: SourcesController
    let text: UIText
    @State private var shown: RecordingFrameAnswer.Frame?
    /// What music-core offers beside the frame: the Notes to take the bars from and the metres to enter.
    @State private var offered: [RecordingFrameAnswer.Offered] = []
    @State private var signatures: [RecordingFrameAnswer.Signature] = []
    /// The Notes «Такты и ритм» takes the bars from when switched on.
    @State private var reference: String?
    @State private var entry = FrameEntry()
    /// Why the last change was not made, in music-core's words (notes with corrections: `unavailable`).
    @State private var refusal: String?
    /// E-frame-4: a change is on its way; the controls wait for it.
    @State private var writing = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            if let shown { content(shown) }
        }
        .task(id: sources.piece) { await read() }
    }

    private func read() async {
        let read = await PieceCore(piece: sources.piece).frame().value
        shown = read?.frame
        offered = read?.offered ?? []
        signatures = read?.signatures ?? []
        entry = FrameEntry(shown?.entered)
        reference = shown.flatMap { Self.reference(of: $0, offered: offered) }
    }

    /// The Notes switching on takes the bars from: the ones they came from while those are still in the piece, else what
    /// «Опора» is first (`FrameChoice.standard`, E-frame-1).
    nonisolated static func reference(of frame: RecordingFrameAnswer.Frame, offered: [RecordingFrameAnswer.Offered]) -> String? {
        if let kept = frame.reference, !kept.removed, let id = kept.id, offered.contains(where: { $0.id == id }) { return id }
        return FrameChoice.standard(offered)
    }

    @ViewBuilder private func content(_ frame: RecordingFrameAnswer.Frame) -> some View {
        Text(text["frame.title"]).overline()
        if let line = frame.line { caption(line, "ink-2") }
        if let overtones = frame.overtones { caption(overtones, "ink-2") }
        Toggle(isOn: Binding(get: { frame.applied }, set: { on in write(frame, reference: on ? reference : nil) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(text["frame.bars"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                Text(frame.applied ? text.format("frame.byNotes", frame.reference?.name ?? "") : text["frame.byRecording"])
                    .dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        }
        .tint(Color.ds("accent"))
        // E-frame-5: with no Notes to take the bars from, it can only be switched off.
        .disabled(writing || (!frame.applied && reference == nil))
        if !frame.applied && reference == nil { caption(text["frame.noNotes"], "ink-2") }
        if offered.count > 1 || (frame.applied && frame.reference?.removed == true && !offered.isEmpty) {
            FrameReferencePicker(reference: Binding(get: { reference }, set: { picked in pick(picked, in: frame) }), offered: offered, offersNone: false, text: text)
                .disabled(writing)
        }
        FrameEntryFields(entry: $entry, signatures: signatures, text: text).disabled(writing)
        // E-frame-6: what was entered goes with the bars as they are; on a removed reference only switching changes them.
        if entry != FrameEntry(frame.entered) {
            Button(writing ? text["frame.writing"] : text["frame.apply"]) { write(frame, reference: frame.applied ? frame.reference?.id : nil) }
                .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                .disabled(writing || frame.reference?.removed == true)
        }
        if let refusal { caption(refusal, "danger") }
        Rectangle().fill(Color.ds("hairline")).frame(height: 1).padding(.vertical, CGFloat.ds("s-2"))
    }

    /// Other Notes picked: while the bars follow Notes, they are written again by these at once; else they wait for the switch.
    private func pick(_ picked: String?, in frame: RecordingFrameAnswer.Frame) {
        reference = picked
        if frame.applied, picked != frame.reference?.id { write(frame, reference: picked) }
    }

    private func write(_ frame: RecordingFrameAnswer.Frame, reference: String?) {
        guard !writing else { return }
        writing = true
        refusal = nil
        Task {
            refusal = await sources.writeFrame(of: frame.id, reference: reference, entered: entry)
            writing = false
        }
    }

    private func caption(_ words: String, _ colour: String) -> some View {
        Text(words).dsType(.caption).foregroundStyle(Color.ds(colour)).fixedSize(horizontal: false, vertical: true)
    }
}
