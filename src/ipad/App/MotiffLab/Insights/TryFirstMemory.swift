import Foundation

/// «Сам»'s hints opened at each place (v1.18 plan item 4 and default 6, the lead's decision 12): an opened hint stays
/// opened there. Kept on this iPad only, by the project (`project(of:)`) and the place's span, in the device's settings,
/// never in the project file or online, and never counted (as `PieceIntro`). A view shown over the piece (other Notes, a
/// version, a draft's view) keeps them for the visit only. The one owner of that state, the workspace's: `load` as the
/// screen appears; the lens reads and opens (`TryFirstRows`).
@MainActor
final class TryFirstMemory: ObservableObject {
    /// The places kept, the oldest first: each the place's key, then its hints opened (`TryFirst.Hint`).
    static let placesKey = "motiff.tryFirst.hints"
    /// The places kept on this iPad at most; a place past them drops the one kept longest ago.
    static let maxPlaces = 500
    private var project: String?
    private var places: [[String]] = []
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// What names the piece's project here: its id, else its file's whole path, so two pieces whose files share a name never
    /// share hints; nil for a view shown over the piece, which keeps them for the visit only.
    static func project(of piece: OpenPiece) -> String? {
        piece.shownOnly ? nil : piece.own?.id ?? piece.file?.path
    }

    /// The piece's project (`project(of:)`), whose places are read and kept from now on; nil for a view shown over the
    /// piece. Changes what the lens shows.
    func load(project: String?) {
        objectWillChange.send()
        self.project = project
        places = project == nil ? [] : defaults.array(forKey: Self.placesKey) as? [[String]] ?? []
    }

    /// The hints opened at `span` of this piece.
    func opened(at span: Range<Double>) -> Set<TryFirst.Hint> {
        let key = key(span)
        return Set(places.last { $0.first == key }?.dropFirst().compactMap(TryFirst.Hint.init(rawValue:)) ?? [])
    }

    /// `hint` opened at `span`: it stays opened there, on this iPad where the piece is a project. Changes what is kept on
    /// this iPad.
    func open(_ hint: TryFirst.Hint, at span: Range<Double>) {
        let key = key(span)
        let hints = opened(at: span).union([hint])
        guard hints != opened(at: span) else { return }
        objectWillChange.send()
        places.removeAll { $0.first == key }
        places.append([key] + TryFirst.Hint.allCases.filter { hints.contains($0) }.map(\.rawValue))
        places = Array(places.suffix(Self.maxPlaces))
        if project != nil { defaults.set(places, forKey: Self.placesKey) }
    }

    /// A place's key: the project and the span's ticks, «3F2504E0-…|1920|3840».
    private func key(_ span: Range<Double>) -> String {
        "\(project ?? "")|\(Int(span.lowerBound.rounded()))|\(Int(span.upperBound.rounded()))"
    }
}
