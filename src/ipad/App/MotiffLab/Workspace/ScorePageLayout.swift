import UIKit

/// ScoreController's part of the page as the screen around it lays it out: room for a drawer at the bottom, the pages'
/// outline for the Contents, where a page's notes start, a page or a tick brought into view, and the places of the fact
/// chosen in Insights ringed.
extension ScoreController {
    /// The pages with their stretches of the piece and their pictures, `width` pixels wide, for the Pages tab.
    func outline(width: CGFloat) async -> [PageOutline] {
        guard shown,
              let answer = try? await scorePage.call(.outline, ["width": Double(width)]) as? [Any]
        else { return [] }
        return answer.compactMap { entry in
            guard let page = entry as? [String: Any], let number = (page["page"] as? NSNumber)?.intValue else { return nil }
            return PageOutline(
                page: number,
                start: (page["start"] as? NSNumber)?.doubleValue ?? 0,
                end: (page["end"] as? NSNumber)?.doubleValue ?? .infinity,
                image: pagePicture(page["image"])
            )
        }
    }

    /// Where the notes on a page (from 1) start, for PDF | Notes (0023); nil before the score is shown.
    func firstTick(onPage page: Int) async -> Double? {
        guard shown, page > 0 else { return nil }
        let tick = try? await scorePage.call(.firstTickOn, ["page": page])
        return (tick as? NSNumber)?.doubleValue
    }

    /// Brings a page to the top of the view, under the bar, in either view, as a turn by hand; not under the pencil, nor while the notes
    /// are covered (`turnsNow`'s reasons). Zoomed in, the size comes back first.
    func showPage(_ page: Int) {
        guard shown, !covered, !ink.down else { return }
        if zoomed { restoreZoom() }
        Task {
            await scorePage.send(.byHand)
            await scorePage.send(.showPage, ["page": page])
        }
    }

    /// Scrolls the page smoothly to where a tick is, without a jump of page (also for the assistant's scope chip).
    func reveal(_ tick: Double) async {
        await scorePage.send(.reveal, ["start": tick])
    }

    /// Rings the places of the fact chosen in Insights (0018 section 6); none clears them. With `scroll` the first comes
    /// into view.
    func highlight(_ places: [Fact.Place], scroll: Bool) {
        ringed = places
        guard shown else { return }
        Task { await showRings(scroll: scroll) }
    }

    /// The places sent to the page again; what it answers that it draws is kept for the tests (`ProbeCounts`, "rings").
    func showRings(scroll: Bool) async {
        let data: [String: Any] = ["places": ringed.map { ["onset": $0.onset, "end": $0.end, "noteIds": $0.noteIds] as [String: Any] }, "scroll": scroll]
        let seen = try? await scorePage.call(.highlight, data)
        ProbeCounts.shared.set("rings", (seen as? NSNumber)?.intValue ?? 0)
    }

    /// Room under the last page for the drawer over the bottom of the score, so the end of the piece can still be read.
    func insetBottom(_ height: CGFloat) {
        guard shown else { return }
        ProbeCounts.shared.mark("inset\(Int(height))")
        Task { await scorePage.send(.inset, ["bottom": Double(height)]) }
    }
}
