import Foundation

/// A labelled place's move as a step of the pen's history (#1434; behavior.md, «Метка: перенести»: «назад» on the margin takes it
/// back): the labels it took from where they were and those it put, which music-core exchanges only while the first are still there.
struct LabelStep: Equatable {
    let taken: [PlaceLabelEntry]
    let put: [PlaceLabelEntry]

    init(taken: [PlaceLabelEntry], put: [PlaceLabelEntry]) {
        self.taken = taken
        self.put = put
    }

    /// The labels that went and came between two states of the piece's.
    init(from before: [PlaceLabelEntry], to after: [PlaceLabelEntry]) {
        self.init(taken: before.filter { !after.contains($0) }, put: after.filter { !before.contains($0) })
    }

    /// As the journal has it (`fields`); nil for anything else, and for a step of none.
    init?(_ value: Any?) {
        guard let fields = value as? [String: Any], !fields.isEmpty else { return nil }
        self.init(taken: PlaceLabelEntry.list(fields["taken"]), put: PlaceLabelEntry.list(fields["put"]))
    }

    var reversed: LabelStep { LabelStep(taken: put, put: taken) }
    var fields: [String: Any] { ["taken": taken.map(\.fields), "put": put.map(\.fields)] }
}
