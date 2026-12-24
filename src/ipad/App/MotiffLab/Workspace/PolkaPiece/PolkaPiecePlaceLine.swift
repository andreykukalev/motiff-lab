import SwiftUI

// The bars and systems of the notes as the page drew them, read from its frames of every bar (`motiff.frames`,
// pencil-marks.ts `BarFrame`: tick, left, right, top, bottom in the document's pixels, and `line`, the system): VoiceOver's
// bars in view, and the system the panel in portrait leaves above it (kit rules, «Панель в книжной, кнопка «Выше или
// ниже»»: «над панелью остаётся одна система нот с текущим местом»). Nothing here draws or decides a height.

/// A bar as the page drew it: where it starts, the system it is on, and its frame: in the notes' view now (`all`), or in
/// the document's pixels, which a scroll or a zoom leaves as they are (`drawn`).
struct PolkaPieceBarFrame: Equatable {
    let tick: Double
    let line: Int?
    let frame: CGRect

    /// Every bar of the `score` in the notes' view; none before the page has drawn them.
    @MainActor
    static func all(in score: ScoreController) async -> [PolkaPieceBarFrame] {
        await drawn(in: score).map { PolkaPieceBarFrame(tick: $0.tick, line: $0.line, frame: score.inView($0.frame)) }
    }

    /// Every bar of the `score` in the document's pixels; none before the page has drawn them.
    @MainActor
    static func drawn(in score: ScoreController) async -> [PolkaPieceBarFrame] {
        guard let frames = try? await score.scorePage.call(.frames) as? [[String: Any]] else { return [] }
        return frames.compactMap { frame in
            func number(_ key: String) -> CGFloat? { (frame[key] as? NSNumber).map { CGFloat($0.doubleValue) } }
            guard let tick = (frame["tick"] as? NSNumber)?.doubleValue, let left = number("left"), let right = number("right"),
                  let top = number("top"), let bottom = number("bottom") else { return nil }
            let area = CGRect(x: left, y: top, width: right - left, height: bottom - top)
            return PolkaPieceBarFrame(tick: tick, line: (frame["line"] as? NSNumber)?.intValue, frame: area)
        }
    }
}

extension PolkaPieceSession {
    /// The system the place starts on, or with no place the first one in view (E-polka-panel-1), as the frame round all
    /// its bars and everything engraved on it, beams and words too (the page's `wholeLine`; a bar's own frame holds its
    /// staves and noteheads alone), in the notes' view; nil before the page has drawn them.
    func placeLine() async -> CGRect? {
        let bars = await PolkaPieceBarFrame.all(in: score)
        let room = CGRect(origin: .zero, size: score.webView.bounds.size)
        let first = score.selectionModel.selection.flatMap { place in bars.filter { $0.tick <= place.onset }.max { $0.tick < $1.tick } }
            ?? bars.first { $0.frame.intersects(room) }
        guard let first else { return nil }
        guard let line = first.line else { return first.frame }
        let staves = bars.filter { $0.line == line }.reduce(first.frame) { $0.union($1.frame) }
        guard let whole = try? await score.scorePage.call(.wholeLine, ["line": line]) as? [String: Any],
              let top = (whole["top"] as? NSNumber)?.doubleValue, let bottom = (whole["bottom"] as? NSNumber)?.doubleValue else { return staves }
        let drawn = score.inView(CGRect(x: 0, y: top, width: 0, height: bottom - top))
        return CGRect(x: staves.minX, y: drawn.minY, width: staves.width, height: drawn.height)
    }

    /// Scrolls the notes so that what is drawn at `line` in their view stands at their top, as far as the pages go. A
    /// system on a page beside the view (the pages turning) is brought into view by the page's own rule instead
    /// (E-polka-panel-4).
    func scrollToTop(_ line: CGRect) async {
        let scroll = score.webView.scrollView
        guard line.maxX > 0, line.minX < scroll.bounds.width else {
            if let place = score.selectionModel.selection { await score.reveal(place.onset) }
            return
        }
        let highest = -scroll.adjustedContentInset.top
        let lowest = max(scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom, highest)
        let target = min(max(scroll.contentOffset.y + line.minY, highest), lowest)
        scroll.setContentOffset(CGPoint(x: scroll.contentOffset.x, y: target), animated: true)
    }
}

/// While the panel is high in portrait: the height of the system with the place goes to `found` as the place changes or
/// the panel becomes high (the iPad turned to portrait too), and the notes bring that system to their top whenever their
/// height changes, so it is the one left above the panel. Read again only for a new place and for other marks at its notes
/// (`Marks`, E-fingers-26), which stand over and under its staves, so the height never chases its own result. Names or a
/// suggestion that come or go bring it there too; a finger pinned or written leaves the notes where the musician has
/// them (`Room`). Over a panel of the normal height they bring it there only where it would not show whole (`cuts`,
/// E-polka-panel-6).
struct PolkaPiecePlaceLineReader: ViewModifier {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var reading: ReadingHelpModel
    @ObservedObject var fingering: FingeringModel
    let layout: PolkaPiecePanelLayout
    let high: Bool
    let normal: Bool
    let found: (CGFloat) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, open: Bool, found: @escaping (CGFloat) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        reading = session.score.reading.model
        fingering = session.score.fingering.model
        self.layout = layout
        high = open && !layout.landscape && layout.chosen == .high
        normal = open && !layout.landscape && layout.chosen == .normal
        self.found = found
    }

    /// What the page draws at the place's notes: the reference notes' names, a suggestion's digits, and the musician's own,
    /// told by what the fingers' tool has written.
    struct Marks: Equatable {
        let names: [ReadingAnchorsAnswer.Anchor]
        let suggestion: FingeringModel.Suggestion?
        let own: [FingerChange]
    }

    /// What the system is read again for: the place it starts at, and the marks on it.
    private struct Read: Equatable {
        let place: Double?
        let marks: Marks
    }

    /// What the notes are brought to the system again for: the height the panel leaves them, and whether names and a
    /// suggestion show at all, not which.
    struct Room: Equatable {
        let notes: CGFloat
        let named: Bool
        let suggested: Bool

        init(notes: CGFloat, marks: Marks) {
            self.notes = notes
            named = !marks.names.isEmpty
            suggested = marks.suggestion != nil
        }
    }

    /// Whether `line`, a system in the notes' view, shows only in part over a panel that leaves them `notes` of their
    /// `room`: the panel covers some of it, or it is cut at the view's top. One the musician had scrolled out of the room
    /// is not brought back.
    nonisolated static func cuts(_ line: CGRect, room: CGSize, notes: CGFloat) -> Bool {
        line.intersects(CGRect(origin: .zero, size: room)) && (line.minY < -1 || line.maxY > notes + 1)
    }

    func body(content: Content) -> some View {
        let marks = Marks(names: reading.anchors, suggestion: fingering.suggestion, own: fingering.digits)
        let read = high ? Read(place: selection.selection?.onset, marks: marks) : nil
        let notes = layout.room.height - layout.height
        return content
            .task(id: read) {
                guard high, let line = await session.placeLine() else { return }
                found(line.height)
            }
            .task(id: high || normal ? Room(notes: notes, marks: marks) : nil) {
                guard high || normal && selection.selection != nil, let line = await session.placeLine() else { return }
                guard high || Self.cuts(line, room: layout.room, notes: notes) else { return }
                await session.scrollToTop(line)
            }
    }
}
