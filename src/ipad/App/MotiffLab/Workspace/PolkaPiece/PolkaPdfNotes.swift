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
/// told, unless «Распознать ноты» is there to say it.
struct PolkaPdfNotesFollow: ViewModifier {
    let session: PolkaPdfSession
    let notes: PolkaPdfNotes?
    /// «Распознать ноты» is open, which breaks nothing: it waits for these notes.
    let asking: Bool
    /// Another panel is.
    let panelOpen: Bool
    /// A recording stands over the pages: what is told waits for them, for nothing of theirs is seen.
    let covered: Bool

    /// Whether a reading that failed is told now: not where it was `told` already, nor under a recording, nor where «Распознать ноты» says it.
    static func tells(_ step: PdfNotesReading.Step, told: Bool = false, asking: Bool, panelsAway: Bool, covered: Bool) -> Bool {
        let failed = if case .unsent = step { true } else { step == .failed }
        return failed && !told && !covered && (!asking || panelsAway)
    }

    /// What the piece opened again would break, none of it going on.
    struct Quiet {
        /// The musician plays with the panels away, which only their next touch brings back (PS-14, BP-08).
        var panelsAway = false
        /// An open panel, a dialog, or all the pages.
        var covered = false
        var metronome = false
        var sightReading = false
        /// The musician writes on the pages, or did just now.
        var writing = false
        var holds: Bool { !panelsAway && !covered && !metronome && !sightReading && !writing }
    }

    func body(content: Content) -> some View {
        content.background {
            if let notes {
                Follower(session: session, notes: notes, reading: notes.reading, contents: session.contents, panels: session.panels,
                         pen: session.stylus.writes, asking: asking, panelOpen: panelOpen, covered: covered)
            }
        }
    }

    private struct Follower: View {
        let session: PolkaPdfSession
        let notes: PolkaPdfNotes
        @ObservedObject var reading: PdfNotesReading
        @ObservedObject var contents: PolkaPdfContents
        @ObservedObject var panels: PolkaPanelsAway
        @ObservedObject var pen: PdfPen
        let asking: Bool
        let panelOpen: Bool
        let covered: Bool
        @ObservedObject private var metronome = Metronome.shared
        @ObservedObject private var pageViews = PageViewModel.shared

        private var quiet: Bool {
            Quiet(panelsAway: panels.away, covered: panelOpen || covered || notes.covered || contents.open, metronome: metronome.running,
                  sightReading: pageViews.concert, writing: pen.writing || pen.fingerOn).holds
        }

        var body: some View {
            Color.clear
                .onAppear { reading.opened(session.piece.id) }
                .onChange(of: reading.step == .ready && quiet, initial: true) { _, may in if may { notes.show(false) } }
                .onChange(of: PolkaPdfNotesFollow.tells(reading.step, told: reading.isTold, asking: asking, panelsAway: panels.away, covered: covered), initial: true) { _, tells in
                    guard tells else { return }
                    let text = session.text
                    session.told.show(reading.trouble(text).map { PolkaSessionNotice(text: text["polkaPdf.scan.failed"], detail: $0) }
                        ?? PolkaSessionNotice(text: text["polkaPdf.notes.failed"], detail: text["polkaPdf.notes.failed.more"]))
                    reading.told()
                }
        }
    }
}
