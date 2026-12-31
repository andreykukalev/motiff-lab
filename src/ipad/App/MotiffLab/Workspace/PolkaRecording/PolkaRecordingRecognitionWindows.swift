import SwiftUI

/// The windows of «Распознать» over the recording's screen: the whole recording (B-119) and a chord put right.
struct PolkaRecordingRecognitionWindows: View {
    let session: PolkaRecordingSession
    @ObservedObject var recognition: PolkaRecordingRecognition
    @ObservedObject var materials: PolkaPieceMaterials

    var body: some View {
        let text = session.text
        switch recognition.window {
        case .whole:
            PolkaRecordingWholeDialog(session: session, recognition: recognition, name: materials.open.map(materials.name(of:)) ?? text["polkaRecording.badge"])
        case .chord:
            if let bar = recognition.shown?.bar {
                PolkaNameDialog(title: text["polkaRecording.read.correct"], field: text["polkaRecording.read.correct.field"], unnamed: bar.chord,
                                action: text["polkaRecording.read.correct.done"], text: text, line: text["polkaRecording.read.correct.line"],
                                initial: recognition.chord(of: bar)?.name ?? "", mayBeEmpty: true, save: recognition.correct) { recognition.window = nil }
            }
        case nil:
            EmptyView()
        }
    }
}
