import Foundation

/// A notice above the shelf (kit, «Уведомление»): what changed; a new place, the place cleared or a bar added has the
/// way back, and a new place the cursor where it stood before it (`cursor`), which the way back puts back too.
struct PolkaSessionNotice: Equatable {
    var text: String
    var bringsBack = false
    var cursor: Double?
    /// The way back's words where they are not «Вернуть прежнее»: what it takes back («Убрать такт 9»), a recording's
    /// segment's «Вернуть прежний» (kit rules, «Запись: отрезок, курсор, скорость»).
    var backTitle: String?
    /// The place the way back takes back, as Play takes it: once the place is another (an edge or a handle moved, another
    /// place), the way back would undo that step instead, so the notice goes (`playRangeChanged`, E-addbar-4).
    var made: Range<Double>?
    var id = UUID()
}
