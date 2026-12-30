import SwiftUI

/// Under the words that a recording's sound is not on this iPad (brief 4.13.2; lane C's question 13): «Добавить файл
/// записи» opens «Файлы», and the sound's file picked becomes the sound of THIS recording here, so the piece keeps its
/// one recording with its segment and marks and no second piece is made. A file that cannot be the sound is said in
/// the notice, with what will do in its (i).
struct PolkaRecordingMissingSound: View {
    @ObservedObject var session: PolkaRecordingSession
    @State private var picking = false

    var body: some View {
        Button(session.text["polkaRecording.missing.add"]) { picking = true }
            .buttonStyle(.polka(.main))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PolkaRecordingWave.margin)
            .padding(.bottom, PolkaSpace.md)
            .polkaCatches()
            .accessibilityIdentifier("ml-recording-add-sound")
            .fileImporter(isPresented: $picking, allowedContentTypes: [.audio]) { result in
                guard case .success(let file) = result else { return }
                Task { await session.restoreSound(from: file) }
            }
    }
}

extension PolkaRecordingSession {
    /// The file picked for a recording whose sound is not here kept as that recording's sound (`RecordingIntake.restore`),
    /// then the recording opened with it; a file refused is told in the notice and the recording stays without sound.
    func restoreSound(from file: URL) async {
        guard sound == .missing, let project = piece.own?.id, let original else { return }
        if let refusal = await RecordingIntake.restore(file, project: project, original: original) {
            return show(PolkaSoundRefusal.notice(refusal, name: file.lastPathComponent, text))
        }
        await open()
    }
}
