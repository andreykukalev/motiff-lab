import Foundation

/// What the musician is told when a sound's file is not taken (brief 6.5: what happened and what to do): the intake's
/// refusal (`PolkaIntakeWords.refusal`) and the notice of the recording's screen when a sound's file picked for a
/// recording whose sound is not here is refused (`PolkaRecordingMissingSound`) name the same reasons, the notice shorter. On the main actor, as the
/// intake's words.
@MainActor
enum PolkaSoundRefusal {
    static func words(_ refusal: RecordingIntake.Refusal, name: String, _ text: UIText) -> (what: String, todo: String) {
        switch refusal {
        case .protected: (text.format("polkaIntake.protected", name), text["polkaIntake.protected.advice"])
        case .noSpace: (text["polkaIntake.noSpace"], text["polkaIntake.noSpace.advice"])
        case .noSound, .unreadable: (text.format("polkaIntake.unreadable", name), text["polkaIntake.unreadable.advice"])
        }
    }

    /// The refusal as a message (kit rules, «Сообщение»): what happened and what will do instead, in one line.
    static func notice(_ refusal: RecordingIntake.Refusal, _ text: UIText) -> PolkaSessionNotice {
        let (short, todo) = switch refusal {
        case .protected: ("polkaIntake.protected.notice", "polkaIntake.protected.instead")
        case .noSpace: ("polkaIntake.noSpace.notice", "polkaIntake.noSpace.todo")
        case .noSound, .unreadable: ("polkaIntake.unreadable.notice", "polkaIntake.unreadable.todo")
        }
        return PolkaSessionNotice(text: text[short], detail: text[todo])
    }
}
