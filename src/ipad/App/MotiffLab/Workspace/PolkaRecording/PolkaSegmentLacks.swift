import Foundation

/// What a recording's segment lacks for «Повтор» and for «Сохранить выделенное как отрезок» (brief 7.1 rule 19: what
/// is missing in two to four words; the action is on the shelf, always in view: «Отсюда», «Досюда»). The one place
/// that words it: the shelf's «Повтор», the session's `cannotSave` and the line over the save button read it here.
enum PolkaSegmentLacks {
    /// «Отрезок не задан» with no segment, «Конец не задан» while only its start is set; nil for one with both ends.
    static func words(_ segment: RecordingSegment?, _ text: UIText) -> String? {
        guard let segment else { return text["polkaRecording.segment.unset"] }
        return segment.end == nil ? text["polkaRecording.segment.endUnset"] : nil
    }
}
