import Foundation

/// What the musician is told when a sound's file is not taken (brief 6.5: what happened and what to do): the intake's
/// refusal (`PolkaIntakeWords.refusal`) and the notice of the recording's screen when a sound's file picked for a
/// recording whose sound is not here is refused (`PolkaRecordingMissingSound`) say it alike, the notice in its (i). On the main actor, as the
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

    /// The refusal as a notice (kit rules, «Весь холст в виде «Лист на пюпитре»», 21.12): two to four words of what
    /// happened, with the whole of it and what will do instead in the notice's (i).
    static func notice(_ refusal: RecordingIntake.Refusal, name: String, _ text: UIText) -> PolkaSessionNotice {
        let said = words(refusal, name: name, text)
        let short = switch refusal {
        case .protected: "polkaIntake.protected.notice"
        case .noSpace: "polkaIntake.noSpace.notice"
        case .noSound, .unreadable: "polkaIntake.unreadable.notice"
        }
        return PolkaSessionNotice(text: text[short], detail: said.what + " " + said.todo)
    }
}
