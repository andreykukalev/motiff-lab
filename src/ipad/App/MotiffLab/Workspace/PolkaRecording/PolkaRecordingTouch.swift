import Foundation

/// What a finger or the Pencil moved along the recording's wave does (kit rules, «Запись: отрезок, курсор, скорость»,
/// 18.12; brief 4.13.10 and 7.26; canvas ZV-06, ZV-07, R-04), by what it took as it went down (`RecordingWaveTouch`): an
/// edge's handle moves the edge, and a bookmark's edge with it, while the second at it goes round; the cursor, and any place inside
/// the segment, moves the cursor with the sound following it; elsewhere a new segment is drawn, the segment before shown dashed until
/// the finger lifts. The playing sound waits for the finger and plays
/// on when it lifts. The gesture is the wave's views'; the segment and the cursor stay the player's.
extension PolkaRecordingSession {
    /// A finger on the wave: what it took, the moment it went down at, the segment and the cursor before it, whether the
    /// sound was playing (it waits while the finger acts) and whether the finger has acted yet.
    struct Drawing: Equatable {
        var taken = RecordingWaveTouch.draw
        let anchor: Int
        let before: RecordingSegment?
        var cursor = 0
        /// A finger, not the stylus or a pointer.
        var finger = true
        /// The farthest it was from where it went down, in points.
        var slip: Double = 0
        var resumes = false
        var drew = false
        /// Listening by one sound: a finger that would drag the cursor within the segment is a touch of a sound until it has gone past a
        /// touch's slip.
        var picks = false
        /// Whether it acts only past the slip, and is a touch of the wave short of it.
        var slips: Bool { taken == .draw || picks }
    }

    /// What a finger that went down `x` points into a row of `rows`, on its bars or `over` them, takes (`RecordingWaveTouch.taken`), by the handles
    /// and the cursor as that row draws them.
    func taken(at x: Double, over: Bool = false, in row: Int, of rows: RecordingWaveRows) -> RecordingWaveTouch {
        let heard = player.heard
        let moment = rows.moment(at: x, in: row)
        return RecordingWaveTouch.taken(at: x, over: over, handles: handles(in: row, of: rows),
                                        cursor: rows.holds(heard, in: row) ? rows.x(of: heard, in: row) : nil,
                                        inside: wholeSegment?.contains(moment) ?? false)
    }

    /// Where the whole segment's handles stand in a row, in points, spread apart while it is short there
    /// (`RecordingWaveTouch.handles`); nil where an edge is not in the row, and with no whole segment.
    func handles(in row: Int, of rows: RecordingWaveRows) -> (start: Double?, end: Double?) {
        guard let whole = wholeSegment else { return (nil, nil) }
        let edges = rows.edges(of: whole, in: row)
        return RecordingWaveTouch.handles(start: edges.start, end: edges.end)
    }

    /// A finger went down on the wave at a moment, taking `taken`: nothing changes until it moves. A drawing whose
    /// gesture never told its end is taken back first, as one the system took away (E-recsaved-9): the segment it
    /// replaced is the segment again and a sound it made wait plays on. With no sound ready it takes nothing
    /// (E-reccursor-9).
    /// `knob`: it is on the cursor's knob, over the bars.
    func beginDraw(_ taken: RecordingWaveTouch = .draw, at moment: Int, finger: Bool = true, knob: Bool = false) {
        endDraw(cancelled: true)
        guard sound == .ready else { return }
        turns.end()
        drawing = Drawing(taken: taken, anchor: moment, before: player.segment, cursor: player.heard, finger: finger,
                          picks: sounds.open && taken == .cursor && !knob)
    }

    /// The finger moved to a moment, `moved` points from where it went down. A new segment starts only once the finger
    /// has gone past a touch's slip (`RecordingWaveTouch.draws`), then lies between where it went down and where it is, in either
    /// order and across rows (`RecordingSegment.between`); an edge moves as far as the finger, as far as an edge may
    /// (`PolkaRecordingEdges.move`, E-reccursor-5); the cursor goes under the finger and the sound follows it (the playback model's drag of the cursor).
    /// An edge near a sound's start stands at it (`PolkaRecordingSounds.snapped`).
    /// The playing sound waits from the first move (E-recsaved-7).
    func draw(to moment: Int, moved: Double) {
        guard var drawn = drawing else { return }
        if !drawn.drew {
            drawn.slip = max(drawn.slip, moved)
            drawing = drawn
            if drawn.slips, !RecordingWaveTouch.draws(after: moved, finger: drawn.finger) || moment == drawn.anchor { return }
            // A segment, an edge or the cursor led somewhere is another place: listening by one sound is over.
            sounds.close()
            drawn.resumes = player.state == .playing
            drawn.drew = true
            drawing = drawn
            take(drawn)
        }
        switch drawn.taken {
        case .draw: player.draw(sounds.snapped(drawn.anchor), sounds.snapped(moment))
        case .cursor: scrub(to: moment)
        case .edge(let edge):
            guard let from = edge == .start ? drawn.before?.start : drawn.before?.end else { return }
            edges.move(edge, to: sounds.snapped(from + moment - drawn.anchor))
            if let whole = wholeSegment { player.audition(RecordingScrub.edgeSecond(at: edge, of: whole)) }
        }
    }

    /// The finger's first move: the playing sound waits for it, the cursor's own way (the model's grab) for the cursor.
    private func take(_ drawn: Drawing) {
        if case .edge = drawn.taken { bookmarks.leadEdges() } else if drawn.taken == .draw { bookmarks.letEdgesGo() }
        if drawn.taken == .cursor {
            player.apply(.grab)
        } else if drawn.resumes {
            player.apply(.press)
        }
    }

    /// The finger lifted, or the system took the gesture away (`cancelled`), which puts back what it changed. A segment
    /// drawn is the segment, the cursor goes to its start (kit rules, «Курсор звука,
    /// место и что звучит»: «Новое место любым путём: курсор в начало того, что звучит», E-reccursor-14), VoiceOver
    /// hears it and a whole segment it replaced has its way back; an edge moved stops its second and is kept with its
    /// bookmark; the cursor dragged stays where it was let go. A sound that waited plays on: the segment drawn from its
    /// start, else from where it was. Taken away, all goes back (E-reccursor-6).
    func endDraw(cancelled: Bool = false) {
        guard let drawn = drawing else { return }
        drawing = nil
        guard drawn.drew else {
            // A finger that only slipped touched the wave where it came down (IN-01).
            if !cancelled, drawn.slips, drawn.finger, !RecordingWaveTouch.draws(after: drawn.slip, finger: true) { touch(at: drawn.anchor) }
            return
        }
        if case .edge = drawn.taken { player.audition(nil) }
        if drawn.taken == .cursor {
            if cancelled { scrub(to: drawn.cursor, jump: true) }
            player.apply(.release(.black, resume: drawn.resumes))
        } else if cancelled {
            bookmarks.letEdgesGo()
            player.hold(segment: drawn.before)
            player.apply(.place(Double(drawn.cursor)))
        } else if case .edge = drawn.taken {
            bookmarks.keepEdges()
        } else {
            if let start = player.segment?.start { place(at: start) }
            announceSegment()
            tellTaken(drawn.before)
        }
        if drawn.resumes, drawn.taken != .cursor { press() }
    }

    /// The wave leaves the room of the plate «Один звук» at its foot: while it is open, and as a finger's drag closed it until the finger
    /// lifts, so that the wave does not move under the finger.
    var plateHolds: Bool { sounds.open || (drawing?.drew == true && sheet.layout.foot > 0) }

    /// What stands beside the finger (canvas ZV-06, ZV-07): how long the segment being drawn is, or where the edge being led stands.
    var fingerWords: String? {
        guard let drawn = drawing, drawn.drew, let whole = wholeSegment else { return nil }
        switch drawn.taken {
        case .draw: return length(from: whole.lowerBound, to: whole.upperBound)
        case .edge(let edge): return edges.moment(of: edge).map(exact)
        case .cursor: return nil
        }
    }

    /// The segment before the finger, shown dashed while a new one is drawn (R-02, E-reccursor-12); nil with none, or while nothing is
    /// drawn.
    var replaced: Range<Int>? {
        guard let drawn = drawing, drawn.drew, drawn.taken == .draw, let before = drawn.before?.range else { return nil }
        return Int(before.lowerBound)..<Int(before.upperBound)
    }
}
