import SwiftUI

/// «Распознать ноты из записи» (canvas B-119): where the bars come from, which recording, what the musician knows of it, and what is sent.
/// With the piece's notes as the frame its metre, tempo and upbeat are theirs, so nothing is asked.
struct PolkaRecordingWholeDialog: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var recognition: PolkaRecordingRecognition
    let name: String
    @State private var byNotes = true
    @State private var tempo = ""
    @EnvironmentObject private var account: Account
    @Environment(\.polkaMaterialsKeeper) private var keeper

    private static let tempos = 30...300

    private var text: UIText { session.text }
    private var close: () -> Void { { recognition.window = nil } }
    /// The piece's notes the bars are taken from; nil where it has none, or the recording is to give them.
    private var frame: String? { byNotes ? FrameChoice.standard(recognition.offer?.offered ?? []) : nil }

    var body: some View {
        PolkaDialog(title: text["polkaRecording.read.dialog"], width: PolkaRecordMeasure.readDialog, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                if let offer = recognition.offer {
                    if FrameChoice.standard(offer.offered) != nil { bars }
                    recording
                    if frame == nil { known(offer) }
                } else {
                    recording
                }
                PolkaRecordingCaution(words: text["polkaRecording.read.caution.whole"])
                PolkaServerBlocked(words: RecordingChooser.blocker(account, text)?.words, text: text)
            }
            .foregroundStyle(PolkaColor.ink)
        } footer: {
            PolkaDialogButtons(note: text["polkaRecording.read.sent.whole"]) {
                Button(text["polkaRecording.read.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text["polkaRecording.read.send.whole"], action: send).buttonStyle(.polka(.main))
                    .polkaUnavailable(waits)
                    .accessibilityIdentifier("ml-recognise-send-whole")
            }
        }
        .task { await recognition.look(account) }
        .onAppear { tempo = recognition.entry.quarterNotesPerMinute.map(String.init) ?? "" }
    }

    @ViewBuilder private var bars: some View {
        PolkaPanelHeading(title: text["polkaRecording.read.bars"])
        PolkaSegments(name: text["polkaRecording.read.bars"], options: [
            PolkaOption(value: true, title: text["polkaRecording.read.bars.notes"]), PolkaOption(value: false, title: text["polkaRecording.read.bars.recording"]),
        ], selection: $byNotes)
        caption(byNotes ? "polkaRecording.read.bars.notes.more" : "polkaRecording.read.bars.recording.more")
    }

    @ViewBuilder private var recording: some View {
        PolkaPanelHeading(title: text["polkaRecording.read.recording"])
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.wave, size: PolkaMeasure.iconMedium).accessibilityHidden(true)
            Text(name).polkaText(PolkaType.label).frame(maxWidth: .infinity, alignment: .leading)
            Text(SourceLayers.duration(session.player.length)).polkaText(PolkaType.body).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func known(_ offer: RecordingFrameAnswer) -> some View {
        PolkaPanelHeading(title: text["polkaRecording.read.known.whole"])
        caption("polkaRecording.read.known.more")
        PolkaFieldColumns {
            PolkaRecordingMetreField(recognition: recognition, text: text)
            PolkaNumberField(label: text["polkaRecording.read.tempo"], typed: $tempo, range: Self.tempos, unknown: text["polkaRecording.read.unknown"],
                             outside: text["polkaRecording.read.tempo.outside"])
            PolkaListField(label: text["polkaRecording.read.pickup"], options: (0...recognition.entry.longestPickup(in: offer.signatures)).map {
                PolkaOption(value: $0, title: $0 == 0 ? text["polkaRecording.read.pickup.none"] : text.count("polkaRecording.read.pickup.count", $0))
            }, selection: $recognition.entry.pickup)
        }
        // A shorter bar has no room for a pickup chosen before.
        .onChange(of: recognition.entry.signature) { _, _ in
            recognition.entry.pickup = min(recognition.entry.pickup, recognition.entry.longestPickup(in: offer.signatures))
        }
        caption("polkaRecording.read.known.guess")
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
    }

    /// Why nothing can be sent now.
    private var waits: String? {
        if let blocked = RecordingChooser.blocker(account, text) { return blocked.words }
        return frame == nil && PolkaTypedNumber(tempo, in: Self.tempos) == .outside ? text["polkaRecording.read.tempo.outside"] : nil
    }

    private func send() {
        guard let keeper else { return }
        if case .number(let beats) = PolkaTypedNumber(tempo, in: Self.tempos) {
            recognition.entry.quarterNotesPerMinute = beats
        } else {
            recognition.entry.quarterNotesPerMinute = nil
        }
        let frame = frame
        recognition.sendWhole(FrameChoice(reference: frame, entered: frame == nil ? recognition.entry : FrameEntry()), account, keeper)
    }
}
