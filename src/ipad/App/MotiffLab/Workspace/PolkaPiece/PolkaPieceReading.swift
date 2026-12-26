import Combine
import SwiftUI
import UIKit

/// The piece screen's reading (canvas B-27, B-66, B-102 to B-104; brief 4.2): how the pages go (PageViewModel, the one
/// owner of «Вид страницы»), how many bars a line has and how even they are (`PieceLinesModel`, the notes engraved again
/// at the place in view), the way back from a fragment zoomed by a pinch,
/// the way back to the playing, and sight-reading (concert mode of ADR 0036, only the pages and the musician's marks).
extension PolkaPieceSession {
    /// Half a page turned followed. Once, from `wire`.
    func wireReading() {
        score.$aheadArea.map { $0 != nil }.removeDuplicates().dropFirst().sink { [weak self] half in
            if half { self?.tellHalfTurned() }
        }.store(in: &following)
    }

    /// The pages in view in words (brief 4.2.6), for the open strip and the notes' value for VoiceOver: «стр. 1 из 4», «стр. 1–2 из 4» with two
    /// to a row, «стр. 1 → 2 из 4» while half of the next page shows over this one (B-103).
    var pagesInView: String {
        pagesWords(page: "polkaPiece.page")
    }

    /// The same under the notes in sight-reading, one page in its own words (canvas D-01: «страница 1 из 5»; S17 of the
    /// 1.22 screen check).
    var sightReadingPages: String {
        pagesWords(page: "polkaPiece.sightReading.page")
    }

    /// The same first on the open line of the pages, «Страница 1 из 5» (canvas IN-20b).
    var openedPages: String {
        pagesWords(page: "polkaPiece.strip.page", pages: "polkaPiece.strip.pages", ahead: "polkaPiece.strip.page.ahead")
    }

    /// The pages in view: one page said by the key `page`, two by `pages`, half of the next one over this by `ahead`.
    private func pagesWords(page: String, pages two: String = "polkaPiece.pages", ahead: String = "polkaPiece.page.ahead") -> String {
        let pages = score.pages
        if score.aheadArea != nil, pages.first < pages.count {
            return text.format(ahead, String(pages.first), String(pages.first + 1), String(pages.count))
        }
        if pages.last > pages.first {
            return text.format(two, String(pages.first), String(pages.last), String(pages.count))
        }
        return text.format(page, String(pages.first), String(pages.count))
    }

    /// Half of the next page shows over this one (B-103): the next turn shows it whole. Not told over the notes alone while
    /// the piece plays: the page follows the sound by itself then, and the halves have their names.
    private func tellHalfTurned() {
        guard !(tools.panels.away && playing) else { return }
        show(PolkaSessionNotice(text: text["polkaPiece.halfTurned"], detail: text.format("polkaPiece.halfTurned.more", String(score.pages.first + 1))))
    }

    /// «Обычный размер»: the chosen size back, on the view nearest.
    func normalSize() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        score.restoreSize()
    }

    /// «Вернуться к игре»: the notes go to where the sound is and follow it again (B-66).
    func returnToPlay() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        score.returnToPlayhead()
    }

    /// «Тактов в строке»: the notes laid out on other lines, the old ones seen until then, the bar at the top still there. «Как в PDF» reads
    /// them from the PDF first where an earlier version did not, and says so when they could not be read (#1349).
    func choose(_ lines: LinesChoice) {
        let model = score.lines
        guard model.ask(lines) else { return }
        guard lines == .source else { return engrave { [piece] in await model.choose(lines, on: piece.id) } }
        Task {
            guard let read = await model.paperIsRead(on: piece.id) else { return }
            guard read else { return show(PolkaSessionNotice(text: text["polkaPiece.linesUnread.pdf"])) }
            engrave { [piece] in await model.choose(lines, on: piece.id) }
        }
    }

    /// «Такты: ровные или плотные», on the same lines.
    func choose(_ spacing: LinesAnswer.Spacing) {
        engrave { [score, piece] in await score.lines.choose(spacing, on: piece.id) }
    }

    /// The title the piece's details wrote («Сведения о пьесе» from «Ещё»): the notes are engraved again under it, at
    /// the place in view.
    func retitled(_ title: String) {
        engrave { [score] in score.retitle(title) }
    }

    /// The notes engraved again after `change`, at the place in view (`KeptPlace`).
    private func engrave(after change: @escaping () async -> Bool) {
        Task { [score] in
            await score.lines.place.keep({ await score.viewPlace() }, after: change, engrave: { await score.engraveScore() },
                                         show: { await score.showPlace($0.place, zoom: $0.zoom, left: $0.left) })
        }
    }

    /// «Игра с листа» (B-27): the sound stops, the chosen size comes back, and only the pages show until its exit slider
    /// is slid to the end, or Esc or Cmd+. is pressed. The mode is never kept: the piece closed or the app opened again is in the normal view (brief 4.2.11,
    /// `PageViewModel.pieceClosed`). The pencil is put away, whichever tool it had: its boundaries are not shown
    /// there, so no touch may set or take one (review of #1072, MUST 1), nor a notehead's a digit (review of #1081).
    /// A take being recorded is kept as it is: nothing there would say that the microphone is on (E-takes-3).
    /// Changes the transport, the microphone, the pencil's tools and PageViewModel's concert mode.
    func startSightReading() {
        if player.state == .playing { player.apply(.press) }
        tools.takes.leave()
        PolkaPencil(self).putAway()
        score.restoreSize()
        PageViewModel.shared.choose(concert: true)
    }

    /// Sight-reading left (its slider slid to the end, VoiceOver's action or escape, Esc or Cmd+.): the screen comes back
    /// and the mode is off.
    func endSightReading() {
        PageViewModel.shared.choose(concert: false)
    }

    /// What Esc and Cmd+. leave over the notes now: sight-reading, else the paper alone, whose panels come back (brief
    /// 4.2.16); nil for neither.
    var leaving: (() -> Void)? {
        if score.concertWanted { return { [weak self] in self?.endSightReading() } }
        guard tools.panels.away else { return nil }
        return { [panels = tools.panels] in panels.bringBack() }
    }
}

/// How far a pinch has zoomed the notes in from the chosen size, as the notice over them says it (B-104): «160 %», nil at
/// the chosen size. Its own object, watched only by what stands over the notes, so a pinch draws nothing else again.
@MainActor
final class PolkaZoomWatch: ObservableObject {
    @Published private(set) var shown: String?
    private var watch: NSKeyValueObservation?
    /// The percent in the interface's language, whole.
    private static let percent = FloatingPointFormatStyle<Double>.Percent(locale: Locale(identifier: UIText.current.language))
        .precision(.fractionLength(0))

    init(score: ScoreController) {
        // KVO tells on the thread of the change, the main one for a view; and at once, as the watch starts: what stands
        // over the notes is built again when a recording's screen leaves them, and the notes may be zoomed then.
        watch = score.webView.scrollView.observe(\.zoomScale, options: [.initial, .new]) { [weak self, weak score] scroll, _ in
            MainActor.assumeIsolated {
                let zoomed = score?.zoomed ?? false
                let scale = scroll.zoomScale / max(scroll.minimumZoomScale, .leastNonzeroMagnitude)
                self?.changed(zoomed ? Double(scale).formatted(Self.percent) : nil)
            }
        }
    }

    private func changed(_ words: String?) {
        if words != shown { shown = words }
    }
}
