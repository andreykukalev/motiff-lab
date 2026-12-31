import Foundation

/// The notes heard in a recording, taken into the open piece (brief 4.12; PolkaMaterialsKeeper has it): the whole recording is with the scan
/// server while the musician goes on, and its notes are kept whichever screen of the piece is on then. The first notes a piece has are its main
/// ones, so it opens again, on the recording as it was, or on the notes of a stretch the musician asked to open; any others stand beside the
/// main ones. Every end is told but the musician's own stop.
@MainActor
final class PolkaHeardNotes {
    private let reopening: PolkaPieceReopening
    private let reading: RecordingReading
    var tell: (PolkaSessionNotice) -> Void = { _ in }

    init(reopening: PolkaPieceReopening, reading: RecordingReading? = nil) {
        (self.reopening, self.reading) = (reopening, reading ?? .shared)
    }

    /// The whole recording. A piece with notes gives their metre and tempo as the hint, which goes where music-core has no grid for it.
    /// `shows`: the recording is on the screen as its notes come.
    func read(_ recording: String, _ choice: FrameChoice, _ account: Account, of piece: OpenPiece, _ text: UIText, shows: @escaping () -> Bool) async {
        guard let project = piece.own?.id else { return }
        await reading.read(.init(project: project, original: recording), account: account, text: text) { heard in
            switch heard {
            case .failure(let problem): tell(PolkaSessionNotice(text: text["polkaRecording.read.failed"], detail: problem.message))
            case .success(let heard):
                _ = await keep(of: recording, in: piece, onRecording: shows, text) { sources in
                    let hint = await sources.gridHint()
                    let fields = SourcesController.hearFields(heard, original: recording, hint: hint, now: SourcesController.now(), frame: choice)
                    return .init(fields: fields, dropped: hint == nil ? nil : "hint", toast: text["polkaRecording.read.done"])
                }
            }
        }
    }

    /// The notes of a stretch, `heard` before; their id, nil where they were not kept.
    func keep(_ heard: [String: Any], of recording: String, in piece: OpenPiece, _ text: UIText) async -> String? {
        var fields = heard
        fields["original"] = recording
        fields["now"] = SourcesController.now()
        return await keep(of: recording, in: piece, onRecording: { false }, text) { _ in .init(fields: fields, dropped: nil, toast: text["polkaRecording.read.stretch.kept"]) }
    }

    /// The piece is left: what is read of it is let go.
    func leave() { reading.stop() }

    private func keep(of recording: String, in piece: OpenPiece, onRecording: @escaping () -> Bool, _ text: UIText,
                      recognised: @escaping @MainActor (SourcesController) async -> SourcesController.Recognised) async -> String? {
        var id: String?
        _ = await reopening.inTurn(piece) { [self] open in
            let sources = SourcesController(piece: open.id, file: open.file)
            guard await sources.refresh() else { return refused(open, PolkaSessionNotice(text: text["polkaMaterials.failed"])) }
            await reopening.rest(open)
            guard await reopening.isKept(open) else { return refused(open, .unwritten(text)) }
            let first = sources.layers.working == nil
            if let why = await sources.keepRecognised(.sourcesNotesHear, await recognised(sources)) {
                return refused(open, PolkaSessionNotice(text: text["polkaRecording.read.failed"], detail: why))
            }
            id = sources.fresh
            let written = await reopening.isKept(open)
            let done = written ? PolkaSessionNotice(text: sources.toast?.text ?? text["polkaRecording.read.done"]) : .unwritten(text)
            guard first else {
                reopening.goOn(open)
                tell(done)
                return written
            }
            let stays = onRecording()
            let opened = await reopening.reopen(open, on: stays ? .recording(recording) : .again(at: nil, told: done))
            if opened, stays { tell(done) }
            return opened
        }
        return id
    }

    private func refused(_ piece: OpenPiece, _ why: PolkaSessionNotice) -> Bool {
        reopening.goOn(piece)
        tell(why)
        return false
    }
}
