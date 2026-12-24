import Combine
import SwiftUI

/// A piece that is only a PDF, open on its screen (PolkaPdfScreen; kit rules, «Полка „Место в центре“, PDF и скрытие
/// панелей»): the pages (`pdf`, which keeps the page on this iPad), whether the panels are away, the notice, and the
/// metronome at the piece's own tempo. It holds them and wires them; what each knows is its own.
@MainActor
final class PolkaPdfSession: ObservableObject {
    let piece: OpenPiece
    let text = UIText.current
    let pdf = PdfController()
    let panels = PolkaPanelsAway()
    let told = PolkaTold()
    /// «Игра с листа»: only the pages until its slider is slid to the end (behavior.ru.md, 4.2.11). Never kept.
    @Published private(set) var sightReading = false
    private var asked = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece) {
        self.piece = piece
    }

    /// The pages read, back at the page left, and the metronome given the piece's tempo. The screen's `.task`; once,
    /// though SwiftUI runs it again when the screen comes back into view.
    func appeared() async {
        guard !asked else { return }
        asked = true
        pdf.$page.first { $0 > 0 }.sink { _ in PolkaSpeed.endOpening() }.store(in: &following)
        // A field over the screen let the keyboard go («Сведения о пьесе»): the pages take the keys and the pedals back,
        // as the notes do.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [pdf] _ in pdf.focusPages() }.store(in: &following)
        await pdf.load(piece: piece.id, text: text)
        Metronome.shared.load(piece: pdf.projectId)
        if pdf.document == nil { PolkaSpeed.endOpening() }
    }

    /// The screen goes: the page is kept on this iPad, the metronome stops, and the project file is written, which says when
    /// the piece was opened last («По дате открытия»); then `saved` is told the file, as after the notes' screen.
    func disappeared(saved: @escaping @MainActor (URL) -> Void) {
        pdf.keepView()
        Metronome.shared.stop()
        let id = piece.id
        guard let file = piece.file else { return }
        Task {
            guard (try? await ProjectFiles.save(piece: id, to: file)) != nil else { return }
            saved(file)
        }
    }

    /// How a PDF shows until its «Ещё» can choose: the pages turning, two side by side in landscape, one whole in portrait.
    nonisolated static func shown(landscape: Bool) -> PageViewSettings.Shown {
        PageViewSettings.Shown(turning: .pages, size: landscape ? .two : .page)
    }

    // MARK: - The pages

    /// The page an arrow brings into view, and whether there is one.
    nonisolated static func next(forward: Bool, first: Int, last: Int, count: Int) -> Int? {
        let page = forward ? last + 1 : first - 1
        return (1...max(count, 1)).contains(page) ? page : nil
    }

    /// Turns by the shelf's arrows or VoiceOver; at an end it is said that there is nothing further (E-pdf-12). A page
    /// enlarged by a pinch comes back to its size first, at an end too.
    func turn(forward: Bool) {
        let nowhere = Self.next(forward: forward, first: pdf.page, last: pdf.lastPage, count: pdf.pageCount) == nil
        if nowhere, !pdf.zoomed { return told.show(PolkaSessionNotice(text: text["polkaPdf.nowhere"])) }
        PolkaSpeed.untilDrawn(PolkaSpeed.pageTurn)
        pdf.turn(forward ? 1 : -1)
    }

    /// The pages in view: «1–2».
    nonisolated static func numbers(first: Int, last: Int) -> String {
        first < last ? "\(first)–\(last)" : "\(first)"
    }

    // MARK: - The panels

    /// «Игра с листа» begun: the metronome stops, a pinch's size goes and the panels are not away any more, so leaving
    /// it brings the usual screen.
    func startSightReading() {
        Metronome.shared.stop()
        pdf.restoreSize()
        panels.bringBack()
        sightReading = true
    }

    func endSightReading() {
        sightReading = false
    }

    /// Whether the panels may go, in sight-reading too: only with pages on the screen.
    var mayHidePanels: Bool { pdf.document != nil }

    /// A touch of a page, which is paper everywhere (canvas PS-14), or Escape: the panels go or are back. In sight-reading
    /// its cover has every touch, so this is Escape, which leaves it.
    func paperTouched() {
        if sightReading { return endSightReading() }
        if panels.away { panels.bringBack() } else { panels.hide() }
    }
}
