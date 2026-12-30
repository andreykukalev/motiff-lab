import SwiftUI

/// What the screen of a piece that is only a PDF has of the reading of its notes (canvas PD-15 to PD-17), given by the
/// library, which goes on with it while the piece is left.
struct PolkaPdfNotes {
    let reading: PdfNotesReading
    /// Something of the library stands over the screen («Сведения о пьесе», «Настройки»).
    let covered: Bool
    /// The piece opened again with its notes read: on its PDF, or on the notes (`true`).
    let show: (_ notes: Bool) -> Void
}

/// Follows the reading on the piece's screen: the notes read, the piece opens again with them, still on its PDF, once
/// nothing is going on that it would break (`Quiet`). Until then «Ноты» in the top bar shows them. A reading that failed is
/// told, unless «Получить ноты» is there to say it.
struct PolkaPdfNotesFollow: ViewModifier {
    let session: PolkaPdfSession
    let notes: PolkaPdfNotes?
    /// «Получить ноты» is open, which breaks nothing: it waits for these notes.
    let asking: Bool
    /// Another panel is.
    let panelOpen: Bool

    /// What the piece opened again would break, none of it going on.
    struct Quiet {
        /// The musician plays with the panels away, which only their next touch brings back (PS-14, BP-08).
        var panelsAway = false
        /// An open panel, a dialog, or all the pages.
        var covered = false
        var metronome = false
        var sightReading = false
        var holds: Bool { !panelsAway && !covered && !metronome && !sightReading }
    }

    func body(content: Content) -> some View {
        content.background {
            if let notes {
                Follower(session: session, notes: notes, reading: notes.reading, contents: session.contents, panels: session.panels, asking: asking, panelOpen: panelOpen)
            }
        }
    }

    private struct Follower: View {
        let session: PolkaPdfSession
        let notes: PolkaPdfNotes
        @ObservedObject var reading: PdfNotesReading
        @ObservedObject var contents: PolkaPdfContents
        @ObservedObject var panels: PolkaPanelsAway
        let asking: Bool
        let panelOpen: Bool
        @ObservedObject private var metronome = Metronome.shared
        @ObservedObject private var pageViews = PageViewModel.shared

        private var quiet: Bool {
            Quiet(panelsAway: panels.away, covered: panelOpen || notes.covered || contents.open, metronome: metronome.running,
                  sightReading: pageViews.concert).holds
        }

        var body: some View {
            Color.clear
                .onAppear { reading.opened(session.piece.id) }
                .onChange(of: reading.step == .ready && quiet, initial: true) { _, may in if may { notes.show(false) } }
                .onChange(of: reading.step, initial: true) { _, step in
                    guard step == .failed, !asking || panels.away else { return }
                    let text = session.text
                    session.told.show(PolkaSessionNotice(text: text["polkaPdf.notes.failed"], detail: text["polkaPdf.notes.failed.more"]))
                    reading.told()
                }
        }
    }
}

/// «PDF | Ноты: 3 из 5» in the top bar while the notes are read (canvas PD-16), in the place of the switch they will have:
/// how far the reading is, what may be done meanwhile and «Остановить» behind it. Read, «PDF | Ноты», which shows them.
struct PolkaPdfNotesSwitch: View {
    @ObservedObject var reading: PdfNotesReading
    let text: UIText
    /// A narrow window has room for the ring alone.
    let narrow: Bool
    let showNotes: () -> Void
    @State private var open = false

    var body: some View {
        if !reading.mayAsk {
            PolkaSourcePlate(name: text["polkaPiece.materials.switch"]) {
                PolkaSourceTab(title: text["polkaPiece.materials.pdf"], chosen: true, action: {})
                    .accessibilityIdentifier("ml-source-pdf")
                if reading.step == .ready {
                    PolkaSourceTab(title: text["polkaPiece.materials.notes"], chosen: false, action: showNotes)
                        .accessibilityIdentifier("ml-source-notes")
                } else {
                    progress
                }
            }
        }
    }

    private var progress: some View {
        Button { open = true } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaPdfNotesRing(done: Double(reading.page) / Double(max(reading.count, 1)))
                if !narrow { Text(text.format("polkaPdf.notes.progress", String(reading.page), String(reading.count))).polkaText(PolkaType.label).monospacedDigit().lineLimit(1) }
            }
            .padding(.horizontal, PolkaSpace.md)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text.format("polkaPdf.notes.progress.spoken", String(reading.page), String(reading.count)))
        .accessibilityIdentifier("ml-notes-progress")
        .polkaPopover(isPresented: $open) {
            PolkaPdfNotesProgress(reading: reading, text: text, stopped: { open = false })
                .foregroundStyle(PolkaColor.ink)
                .padding(PolkaSpace.sm)
                .frame(width: PolkaPdfMeasure.notesPopover)
        }
    }
}

/// How far the reading of the notes is, what may be done meanwhile and «Остановить» (canvas PD-16): behind the top bar's
/// progress and in «Получить ноты».
struct PolkaPdfNotesProgress: View {
    @ObservedObject var reading: PdfNotesReading
    let text: UIText
    var stopped: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text.format("polkaPdf.notes.reading", String(reading.page), String(reading.count))).polkaText(PolkaType.cardTitle)
                .accessibilityAddTraits(.isHeader)
            Text(text["polkaPdf.notes.reading.more"] + (reading.step == .reading ? " " + text["polkaPdf.notes.reading.stop"] : "")).polkaText(PolkaType.body)
                .fixedSize(horizontal: false, vertical: true)
            if reading.step == .reading {
                Button {
                    stopped()
                    reading.stop()
                } label: {
                    Text(text["polkaPdf.notes.stop"]).frame(maxWidth: .infinity)
                }
                .buttonStyle(.polka(.normal))
                .accessibilityIdentifier("ml-notes-stop")
            }
        }
    }
}

/// How far the reading is, a ring filled from its top.
private struct PolkaPdfNotesRing: View {
    let done: Double

    var body: some View {
        let line = PolkaPdfMeasure.notesRingLine
        ZStack {
            Circle().stroke(PolkaColor.line, lineWidth: line)
            Circle().trim(from: 0, to: min(max(done, 0), 1)).stroke(PolkaColor.ink, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.radians(-.pi / 2))
        }
        .frame(width: PolkaPdfMeasure.notesRing, height: PolkaPdfMeasure.notesRing)
        .accessibilityHidden(true)
    }
}
