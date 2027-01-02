import Combine
import SwiftUI

/// What the marks need of the score they are drawn on (ADR 0031 section 3, v1.6 i-10b), as `PenScore`, `CheckScore`
/// and `SourcesScore`: the page and the piece, whether the pages are drawn and the Pen is on, whether the
/// Check drawer is open (handed in as a value), a tick brought into view, the versions drawn again with the layers, and the problem line. ScoreController, the
/// composition root, is it.
@MainActor
protocol MarksScore: AnyObject {
    /// The score's page, the one way to its functions (`PageCommand`).
    var scorePage: ScorePage { get }
    /// The piece open in music-core; nil while none is.
    var pieceId: Int32? { get }
    /// Whether the pages are drawn, so marks can go on them.
    var shown: Bool { get }
    /// Whether the Check drawer is open: its flags show then even with extra information off (`CheckModel.drawerOpen`).
    var checkDrawerOpen: Bool { get }
    /// The page scrolled smoothly to where a tick is.
    func reveal(_ tick: Double) async
    /// The versions drawn again: their markers follow the kinds of extra information shown.
    func drawVersions() async
}

/// The player's marks on the score (ADR 0031 section 3, S6): the margin notes, highlights and inked bars as music-core
/// answered the last mark call, the layers of marks hidden and the piece's own settings they are
/// kept in, and where the bookmarks' flags stand. It owns this state and the
/// rules of its own: the layers and the kinds of extra
/// information a piece has, and reading and keeping the piece's settings through music-core. Since v1.6 i-10b it changes a
/// mark and draws music-core's answer, draws the bookmarks' flags and sends what the page hides, through the score it is given
/// (`MarksScore`), as CheckModel does; the views observe this model.
@MainActor
final class MarksModel: ObservableObject {
    /// The layers of the player's marks (0018 section 5), which show as before.
    static let layers = ["ink", "notes", "analysis"]
    /// The signs of the player's phrases, the names and flags of their places and their fingering digits: layers this iPad shows or
    /// hides in every piece at once.
    private static let deviceLayers = ["phrases", "places", "fingering"]
    /// What the musician writes, which one switch of «Чтение нот» shows or hides (canvas B-96): drawings, notes in words, names of places.
    nonisolated static let written = ["ink", "notes", "places"]
    /// Extra information (testing item 33): what the app adds over the notes, off by default behind the ⓘ button, each
    /// kind with its own switch: differences from versions, the bars taken from a version, and the Check flags.
    static let extra = ["performance", "taken", "check"]
    private static let layerIds = layers + deviceLayers + ["extra"] + extra

    @Published private(set) var markCount = 0
    /// The margin notes, highlights and inked bars, as music-core answered the last mark call.
    @Published private(set) var marks = MarksShelf()
    /// The layers of marks hidden on the page (0018 section 5), kept with the piece as `layers.*` settings.
    @Published private(set) var hiddenLayers: Set<String> = []
    /// The piece's own settings that are read, by id, as the project keeps them (`loadSettings`).
    private var pieceOverrides: [String: String] = [:]
    /// Where the bookmarked places start, as their flags stand in the notes, and the named ones, which stand by their names.
    private var flags: [Double] = []
    private var placeNames: [PlaceNameSign] = []

    /// The note in words that is open.
    let desk = NoteDesk()
    /// The score the marks are drawn on, set by the root once it is made.
    weak var score: MarksScore?
    /// The settings in force for a piece with these overrides of its own: the device's, the piece's over them.
    private let resolved: @MainActor ([String: String]) -> [String: String]
    /// The words of the labels the page draws beside the marks.
    private let text = UIText.current
    private var following: AnyCancellable?
    /// The device's settings followed.
    private weak var settings: DeviceSettings?

    /// `resolved`: the device's settings with a piece's own over them (DeviceSettings.resolved).
    init(resolved: @escaping @MainActor ([String: String]) -> [String: String]) {
        self.resolved = resolved
        desk.marks = self
    }

    /// Follows what of the marks the device's settings show («Чтение нот» of «Настройки»), over an open piece too.
    func follow(_ settings: DeviceSettings) {
        self.settings = settings
        following = settings.$values.map { $0.filter { $0.key.hasPrefix("layers.") } }.removeDuplicates().dropFirst()
            .receive(on: DispatchQueue.main).sink { [weak self] _ in self?.deviceSettingsChanged() }
    }

    /// Draws the marks music-core answered (`marks`, `ink.add`, `ink.remove`, a note or a highlight changed), and keeps
    /// them with how many strokes of ink the piece has; a refusal changes nothing.
    func draw(_ answer: String) async {
        guard let object = Self.taken(answer) else { return }
        let ink = object["ink"] as? [Any] ?? []
        let shelf = MarksShelf(object: object)
        markCount = ink.count
        desk.marksChange(from: marks, to: shelf)
        marks = shelf
        await score?.scorePage.send(.draw, ["marks": ink])
        await drawNotes()
    }

    /// Another note is open, or none: their signs and the frame of the open one are drawn again.
    func notesChanged() {
        guard score?.shown == true else { return }
        Task { await drawNotes() }
    }

    /// The notes' signs, a new note's among them, and the highlights.
    private func drawNotes() async {
        let open = desk.draft
        let notes: [[String: Any]] = marks.numbered(with: open).map { entry in
            let note = entry.note
            return ["id": note.id, "tick": note.onset, "end": note.end, "number": entry.number, "open": open.map { $0.id ?? "" } == note.id,
             "label": entry.spoken(text)]
        }
        let highlights: [[String: Any]] = marks.highlights.map { ["id": $0.id, "start": $0.onset, "end": $0.end, "ink": $0.colour] }
        await score?.scorePage.send(.notes, ["notes": notes, "highlights": highlights])
    }

    /// A change to the marks through music-core; the answer is drawn unless `draws` is false, for the first of two calls
    /// that make one change, so the page never shows it half done. Whether music-core took it; where it did not, the marks as
    /// they are kept are drawn, for the page may show the change already (what the eraser passed is gone from it).
    @discardableResult
    func changeMarks(_ piece: Int32, _ call: PieceCore.Call, _ request: [String: Any], draws: Bool = true) async -> Bool {
        let text = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(call, text) }
        let taken = Self.taken(answer) != nil
        if draws {
            let kept = taken ? answer : await MusicCore.run { PieceCore(piece: piece).send(.marks) }
            await draw(kept)
        }
        return taken
    }

    /// The marks music-core answers a change with; nil where it refused it.
    private static func taken(_ answer: String) -> [String: Any]? {
        facadeObject(answer).flatMap { $0["error"] == nil ? $0 : nil }
    }

    // MARK: - Bookmarks

    /// The bookmarks in the notes, at the start of each place: a flag (kit rules, «Закладка в нотах»; NT-03), or for those of
    /// `names` the place's name («Имя места»; #1433).
    func showBookmarks(_ shelf: BookmarkShelf, names: [PlaceNameSign] = []) {
        flags = shelf.bookmarks.filter { bookmark in !names.contains { $0.id == bookmark.id } }.map(\.onset)
        placeNames = names
        guard let score, score.shown else { return }
        Task { await drawBookmarks() }
    }

    func drawBookmarks() async {
        await score?.scorePage.send(.bookmarks, ["ticks": flags, "names": placeNames.map(\.fields)])
    }

    // MARK: - Layers and the piece's settings

    /// Whether the player's fingering shows: its own switch of «Чтение нот» alone says.
    var fingeringShown: Bool { !hiddenLayers.contains("fingering") }

    /// The kinds of extra information this piece has: the differences and taken bars with a version (`hasVersions`, from
    /// the screen that observes SourcesModel), Check with flags (`hasFlags`, Check's).
    func pieceExtra(hasVersions: Bool, hasFlags: Bool) -> [String] {
        Self.extra.filter { item in
            switch item {
            case "check": hasFlags
            default: hasVersions
            }
        }
    }

    /// Whether a kind of extra information shows: extra information is on, and that kind is.
    func extraShown(_ item: String) -> Bool {
        !hiddenLayers.contains("extra") && !hiddenLayers.contains(item)
    }

    /// What the musician writes now shows at once, in this piece and every other: what one switch of «Чтение нот» hides
    /// is turned on together (`written`), so that the switch says what the notes show.
    func showWritten() {
        hiddenLayers.subtract(Self.written)
        settings?.set(Self.written.map { "layers.\($0)" }, "on")
    }

    /// What the page hides: the layers hidden, Check while neither extra information nor the Check drawer shows it, and
    /// the player's fingering while it does not show (`fingeringShown`).
    func applyLayers() async {
        guard let score, score.shown else { return }
        var hidden = Self.layers.filter(hiddenLayers.contains)
        if !extraShown("check") && !score.checkDrawerOpen { hidden.append("check") }
        hidden += ["phrases", "places"].filter(hiddenLayers.contains)
        if !fingeringShown { hidden.append("fingering") }
        await score.scorePage.send(.layers, ["hidden": hidden])
    }

    /// The piece's own choices (`settings` on the piece), as apps before 2.0 kept them: its layers, but for those the switches of
    /// «Чтение нот» hold for every piece (an old choice would leave such a switch without effect). The level an older piece kept
    /// (`phrases.granularity`) is no choice any more: the score shows phrases (the phrases spec, v1.2).
    func loadSettings(of piece: Int32) async {
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.settings) }
        let overrides = facadeObject(answer)?["overrides"] as? [String: String] ?? [:]
        pieceOverrides = overrides.filter { id, _ in id.hasPrefix("layers.") && !Self.written.contains { id == "layers.\($0)" } }
        hiddenLayers = layersHidden()
    }

    /// The device's settings changed in the sheet: the layers hidden follow, where the piece has no choice of its own, and
    /// the page follows at once.
    func deviceSettingsChanged() {
        hiddenLayers = layersHidden()
        Task {
            await applyLayers()
            await score?.drawVersions()
        }
    }

    /// The layers hidden: the piece's own choice, else the device's (0018 section 10).
    private func layersHidden() -> Set<String> {
        let values = resolved(pieceOverrides)
        return Set(Self.layerIds.filter { values["layers.\($0)"] == "off" })
    }
}
