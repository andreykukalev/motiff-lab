import SwiftUI

/// «Участок» and «Вся запись» under «Распознать» (canvas ZV-38); with no segment only the second. A touch sends nothing.
struct PolkaRecordingWays: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var recognition: PolkaRecordingRecognition
    let stretch: () -> Void
    let whole: () -> Void

    var body: some View {
        let text = session.text
        VStack(alignment: .leading, spacing: 0) {
            if let segment = session.wholeSegment {
                let span = session.span(from: segment.lowerBound, to: segment.upperBound)
                way(.canvas(.wavePlace), "polkaRecording.read.stretch", recognition.kept == nil ? span : text.format("polkaRecording.read.stretch.known", span), stretch)
                    .accessibilityIdentifier("ml-recognise-stretch")
            }
            way(.icon(.wave), "polkaRecording.read.whole", SourceLayers.duration(session.player.length), whole)
                .accessibilityIdentifier("ml-recognise-whole")
        }
        .polkaUnavailable(session.soundWaits)
    }

    private func way(_ sign: PolkaMoreItem.Sign, _ name: String, _ detail: String, _ act: @escaping () -> Void) -> some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            act()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                sign.drawn(PolkaMeasure.iconMedium).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    Text(session.text[name]).polkaText(PolkaType.label.sized(PolkaRecordMeasure.readWayName))
                    Text(detail).polkaText(PolkaType.body.sized(PolkaRecordMeasure.readWayDetail)).foregroundStyle(PolkaColor.textMuted)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, PolkaSpace.md)
            .frame(maxWidth: .infinity, minHeight: PolkaRecordMeasure.readWayRow, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .combine)
    }
}

/// «Распознать участок» (canvas B-153): what leaves the iPad, what comes of it and how far to trust it, what the musician knows, and the one
/// button that sends. Then how far the reading is, or why it came to nothing. In a narrow window it first offers the two ways.
struct PolkaRecordingRecognisePanel: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var recognition: PolkaRecordingRecognition
    @ObservedObject var reading: RecordingReading
    let layout: PolkaPiecePanelLayout
    let stretch: () -> Void
    let close: () -> Void
    @EnvironmentObject private var account: Account

    init(session: PolkaRecordingSession, recognition: PolkaRecordingRecognition, layout: PolkaPiecePanelLayout, stretch: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        self.recognition = recognition
        reading = recognition.reading
        self.layout = layout
        self.stretch = stretch
        self.close = close
    }

    private var text: UIText { session.text }

    /// The segment is with the server now.
    private var going: Bool {
        reading.progress(project: session.piece.own?.id, original: session.original ?? "") != nil
    }

    var body: some View {
        let asks = recognition.asksStretch
        PolkaPiecePanelHost(layout: layout, title: text[asks ? "polkaRecording.read.stretch.title" : "polkaPiece.source.recognise"], icon: .note,
                            row: PolkaRecordingSegmentRow(session: session), text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if !asks {
                    PolkaRecordingWays(session: session, recognition: recognition, stretch: stretch) {
                        close()
                        recognition.window = .whole
                    }
                } else if going {
                    PolkaPdfNotesProgress(at: nil, text: text, stop: reading.keeping ? nil : { reading.stop() }, said: (reading.step.words(text), text["polkaRecording.read.more"]))
                } else if let segment = session.wholeSegment {
                    asking(segment)
                } else {
                    PolkaMissingLine(words: text["polkaRecording.read.noSegment"]).accessibilityIdentifier("ml-recognise-no-segment")
                }
            }
            .foregroundStyle(PolkaColor.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
        } footer: {
            if asks, !going, session.wholeSegment != nil { foot }
        }
        .task { await recognition.look(account) }
        .onChange(of: session.wholeSegment) { _, now in recognition.segmentChanged(to: now) }
        .onAppear { recognition.panelOpen = true }
        .onDisappear { recognition.panelOpen = false }
    }

    @ViewBuilder private func asking(_ segment: Range<Int>) -> some View {
        PolkaPanelHeading(title: text["polkaRecording.read.sent"])
        Text(text.format("polkaRecording.read.sent.stretch", session.length(from: segment.lowerBound, to: segment.upperBound)))
            .polkaText(PolkaType.body).fixedSize(horizontal: false, vertical: true)
        PolkaRecordingCaution(words: text["polkaRecording.read.caution"])
        PolkaPanelHeading(title: text["polkaRecording.read.known"])
        PolkaRecordingMetreField(recognition: recognition, text: text)
        PolkaListField(label: text["polkaRecording.read.key"], options: [PolkaOption(value: nil, title: text["polkaRecording.read.unknown"])]
            + (recognition.offer?.keys ?? []).map { PolkaOption(value: $0, title: $0.name) }, selection: $recognition.key)
        if let problem = recognition.problem { PolkaProblemLine(line: problem) }
        PolkaRecordingBlocked(text: text)
    }

    private var foot: some View {
        Button { recognition.send(account) } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(text["polkaRecording.read.send"])
                PolkaProMark()
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main))
        .polkaUnavailable(RecordingChooser.blocker(account, text)?.words ?? session.soundWaits)
        .accessibilityIdentifier("ml-recognise-send")
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.md)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { PolkaRule() }
    }
}

/// How far to trust what comes, a `warn` bar at its side (canvas B-153).
struct PolkaRecordingCaution: View {
    let words: String

    var body: some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PolkaRecordMeasure.readCautionGround)
            .overlay(alignment: .leading) { Rectangle().fill(PolkaColor.warn).frame(width: PolkaRecordMeasure.readCautionBar) }
            .clipShape(RoundedRectangle(cornerRadius: PolkaRecordMeasure.readCautionRadius))
    }
}

/// The metre the musician knows, of those music-core has bars for.
struct PolkaRecordingMetreField: View {
    @ObservedObject var recognition: PolkaRecordingRecognition
    let text: UIText

    var body: some View {
        PolkaListField(label: text["polkaRecording.read.metre"], options: [PolkaOption(value: nil, title: text["polkaRecording.read.unknown"])]
            + (recognition.offer?.signatures ?? []).map { PolkaOption(value: $0.signature, title: $0.signature) }, selection: $recognition.entry.signature)
    }
}

/// What stands in the way of the scan server here, and signing in where that is it; nothing where nothing does.
struct PolkaRecordingBlocked: View {
    let text: UIText
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var windows: PolkaAccountWindows

    var body: some View {
        if let blocked = RecordingChooser.blocker(account, text) {
            PolkaMissingLine(words: blocked.words, action: account.options != nil && account.player == nil
                ? PolkaAction(title: text["polkaRecording.read.signIn"]) { windows.signIn(account) } : nil)
                .accessibilityIdentifier("ml-recognise-blocked")
        }
    }
}
