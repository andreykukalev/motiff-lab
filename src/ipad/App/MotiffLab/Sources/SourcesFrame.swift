import Foundation

/// «Такты и ритм» on a recording's notes already recognised (v1.8 з-6, decision record 0037 section 4), the controller's
/// one step for it: music-core writes the notes again (sources.notes.frame) and the piece opens again on them, as
/// «Сделать рабочими» does. How the bars come out is music-core's; the recording notes' ⓘ (`Workspace/RecordingFrameInfo`)
/// only chooses.
extension SourcesController {
    /// The recording's notes `id` written again on the frame from the Notes `reference`, or by the recording with nil (guessed
    /// again, deterministic, 0016), with `entered` ({} for nothing). Saved, then the piece opens again in this screen's place,
    /// the toast on the next screen with an Undo that writes the file back (nothing lost without undo). Answers music-core's
    /// words when it refused, notes with corrections among them; nil once written.
    func writeFrame(of id: String, reference: String?, entered: FrameEntry) async -> String? {
        guard let before = await snapshot() else { return status ?? text["sources.sheet.failed"] }
        // Shape of the call (facade contract 17, з-5): {"id", "reference": id or null, "entered": {…} or {}}.
        let request = facadeRequest(["id": id, "reference": reference ?? NSNull(), "entered": entered.fields])
        let answer = await PieceCore(piece: piece).writeFrame(request)
        guard let written = answer.value else { return answer.message ?? text["sources.sheet.failed"] }
        await save()
        await tell(SourcesToast(text: Self.frameToast(written.frame, text: text), undo: .restore(before)), reopening: true)
        return nil
    }

    /// What the toast says once the notes are written again: why the Notes were not applied («Совпало 18 % нот…»), else
    /// whose bars they now have.
    nonisolated static func frameToast(_ frame: RecordingFrameAnswer.Frame?, text: UIText) -> String {
        if let refused = frame?.refused { return refused }
        guard let frame, frame.applied, let name = frame.reference?.name else { return text["frame.toastByRecording"] }
        return text.format("frame.toastByNotes", name)
    }
}
