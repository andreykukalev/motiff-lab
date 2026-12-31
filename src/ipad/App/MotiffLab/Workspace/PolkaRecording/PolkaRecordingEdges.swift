import UIKit

/// The edges of the recording's segment moved, by a finger on a handle (PolkaRecordingTouch.swift) and without one, by a tenth of a second
/// or to a sound's start beside it; a bookmark that the segment is goes with it (PolkaRecordingBookmarks). How far an edge may go is the
/// player's rule.
@MainActor
final class PolkaRecordingEdges {
    private let player: RecordingPlayer
    private let bookmarks: PolkaRecordingBookmarks
    private let sheet: PolkaRecordingSheet
    private let text: UIText

    init(player: RecordingPlayer, bookmarks: PolkaRecordingBookmarks, sheet: PolkaRecordingSheet, text: UIText) {
        self.player = player
        self.bookmarks = bookmarks
        self.sheet = sheet
        self.text = text
    }

    /// VoiceOver's way to move an edge: a tenth of a second earlier or later, by the player's rule, a bookmark's edge with
    /// it; the wave shows the edge, and VoiceOver hears its new time.
    func nudge(_ edge: RecordingSegment.Edge, later: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.leadEdges()
        player.nudge(edge, later: later)
        bookmarks.keepEdges()
        tell(edge)
    }

    /// VoiceOver's way to a sound's start: the edge stands at the moment, as after a drag.
    func lead(_ edge: RecordingSegment.Edge, to moment: Int) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.leadEdges()
        move(edge, to: moment)
        bookmarks.keepEdges()
        tell(edge)
    }

    /// The wave shows an edge that was moved, and VoiceOver hears its new time.
    private func tell(_ edge: RecordingSegment.Edge) {
        guard let moment = moment(of: edge) else { return }
        sheet.show(moment)
        UIAccessibility.post(notification: .announcement, argument: PolkaWaveLabels.exact(moment, text))
    }

    /// A handle of the segment dragged along the wave (PolkaRecordingTouch.swift): its edge goes to the moment, as far as
    /// an edge may (`RecordingSegment.moved`: the recording's ends, the least segment from the other edge).
    func move(_ edge: RecordingSegment.Edge, to moment: Int) {
        guard let segment = player.segment, let stands = self.moment(of: edge) else { return }
        player.hold(segment: segment.moved(edge, by: moment - stands, length: player.length))
    }

    /// Where an edge of the segment stands; nil with no segment, and for an end still open.
    func moment(of edge: RecordingSegment.Edge) -> Int? {
        switch edge {
        case .start: player.segment?.start
        case .end: player.segment?.end
        }
    }
}
