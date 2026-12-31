import UIKit

/// What the keyboard does on a recording's screen in place of a finger, beside Space and the page-turner's keys: the screen has no buttons
/// for the wave's scale and the segment's edges (kit rules, «Жесты»; instruction, «То же без жестов»). The arrows go by the sounds, the
/// bookmarks and the rows. iPadOS lists them by `title` while ⌘ is held.
@MainActor
struct PolkaRecordingKeyAction {
    let input: String
    let modifiers: UIKeyModifierFlags
    let title: (UIText) -> String
    let act: (PolkaRecordingSession) -> Void

    static let all: [Self] = scale + edges + wave

    private static let scale = [
        Self(input: "+", modifiers: .command, title: { $0["polkaRecording.zoom.closer"] }, act: { $0.scale(closer: true) }),
        // The «+» of ⌘ typed without ⇧: iPadOS lists none without a title.
        Self(input: "=", modifiers: .command, title: { _ in "" }, act: { $0.scale(closer: true) }),
        Self(input: "-", modifiers: .command, title: { $0["polkaRecording.zoom.farther"] }, act: { $0.scale(closer: false) }),
    ]

    private static let edges = [
        Self(input: "[", modifiers: .command, title: { $0["polkaRecording.edge.startHere"] }, act: { $0.markEdge(.start) }),
        Self(input: "]", modifiers: .command, title: { $0["polkaRecording.edge.endHere"] }, act: { $0.markEdge(.end) }),
        beside(.start, later: false), beside(.start, later: true), beside(.end, later: false), beside(.end, later: true),
    ]

    private static let wave = [
        Self(input: UIKeyCommand.inputLeftArrow, modifiers: .command, title: { $0["polkaRecording.bookmark.previous"] },
             act: { $0.bookmarks.chooseNeighbour(after: false) }),
        Self(input: UIKeyCommand.inputRightArrow, modifiers: .command, title: { $0["polkaRecording.bookmark.next"] },
             act: { $0.bookmarks.chooseNeighbour(after: true) }),
        Self(input: UIKeyCommand.inputUpArrow, modifiers: .command, title: { $0["polkaRecording.wave.up"] }, act: { $0.sheet.turn(later: false) }),
        Self(input: UIKeyCommand.inputDownArrow, modifiers: .command, title: { $0["polkaRecording.wave.down"] }, act: { $0.sheet.turn(later: true) }),
        Self(input: "j", modifiers: .command, title: { $0["polkaRecording.wave.cursor"] }, act: { $0.sheet.follow($0.player.heard) }),
    ]

    /// ⌥ and an arrow lead the segment's start to the sound beside it, with ⇧ too its end; a tenth of a second where none was heard.
    private static func beside(_ edge: RecordingSegment.Edge, later: Bool) -> Self {
        Self(input: later ? UIKeyCommand.inputRightArrow : UIKeyCommand.inputLeftArrow, modifiers: edge == .start ? .alternate : [.alternate, .shift],
             title: { text in
                 [text[edge == .start ? "polkaRecording.edge.start" : "polkaRecording.edge.end"],
                  text[later ? "polkaRecording.edge.nextSound" : "polkaRecording.edge.previousSound"]].joined(separator: ". ")
             },
             act: { session in
                 guard let moment = session.edges.moment(of: edge) else { return }
                 if let start = session.sounds.start(beside: moment, later: later) {
                     session.edges.lead(edge, to: start)
                 } else {
                     session.edges.nudge(edge, later: later)
                 }
             })
    }

    /// The commands of all of them calling `action`, the view's, ahead of the system's own.
    static func commands(_ text: UIText, action: Selector) -> [UIKeyCommand] {
        all.map { key in
            let command = UIKeyCommand(title: key.title(text), action: action, input: key.input, modifierFlags: key.modifiers)
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    /// What a command pressed does.
    static func of(_ command: UIKeyCommand) -> Self? {
        all.first { $0.input == command.input && $0.modifiers == command.modifierFlags }
    }
}
