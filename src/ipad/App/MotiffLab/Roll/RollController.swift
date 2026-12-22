import SwiftUI
import WebKit

/// The piano roll in the drawer (0018 section 4): the web app's own roll (Scripts/roll/piano-roll.ts) on canvas in a web
/// view of its own (Web/roll.html), as the score is. music-core gives its data (`roll`: the notes and bars packed as the
/// roll reads them, and their names spelled as the score spells them). Swift tells it where the player is and what is
/// selected, and lights the places of the fact chosen in Insights; what the player does on it comes back here: bars dragged across or a bar number tapped select those bars,
/// Escape clears the selection (a tap never does, #338), Space plays or pauses; the playhead dragged or nudged by a beat moves
/// the player there, and a tap inside the loop or the selection plays from there (v0.2); with the note editor on (testing item
/// 15), a note moved, added or taken out goes to music-core as a correction on the draft. Since v0.5.2 (#479 item 23) the
/// roll is where notes are edited: its own modes, Navigate and Edit notes (RollMode, who edits is RollInput's), the zoom on
/// each axis it reports and Swift draws (RollTools), and a drag across its bar numbers selecting by beats as the score does.
@MainActor
final class RollController: NSObject, ObservableObject {
    /// The mode chosen on the roll's switch (#479 item 23); Edit notes holds while the note editor is open.
    @Published var mode: RollMode = .navigate {
        didSet {
            guard mode != oldValue else { return }
            sendEditor()
        }
    }
    /// The bars and the octaves in view, as the roll last reported them; nil until it has.
    @Published private(set) var zoom: RollZoom?
    /// The mode the roll is in: Edit notes only while the editor is open, and never in Expand.
    var shownMode: RollMode { RollMode.shown(chosen: mode, editorOpen: editorState != nil, bound: passage != nil) }
    /// The passage Expand shows (#521 19), which the roll is bound to while it is shown there; nil in the drawer.
    private(set) var passage: Range<Double>?
    /// Whether each note carries its name (the web app's Note names chip, the setting "roll.noteNames").
    @Published var noteNames = true {
        didSet {
            if loaded { Task { await page.noteNames(noteNames) } }
            if !DeviceSettings.shared.values.isEmpty { DeviceSettings.shared.set("roll.noteNames", noteNames ? "on" : "off") }
        }
    }
    /// What the notes are coloured by: "hand", "track" or "voice".
    @Published private(set) var colourBy = "hand"
    /// Whether another colour scheme tells this piece's notes apart.
    @Published private(set) var canChangeColour = false
    /// Why the last load did not show the notes (music-core gave no roll, the page refused them); nil once a load has.
    @Published private(set) var problem: String?
    /// Whether the roll shows no notes because its load failed: it says so in its place (RollSurface), and opened again
    /// it loads again. A load again that failed leaves the notes shown before.
    var failed: Bool { problem != nil && !loaded }

    /// A bar tapped or a stretch dragged on the roll's bar numbers or the selection's handles, with its gesture for the
    /// selection's history (#511 11); `byBeats` says how a drag selects (by beats where the score does).
    var picked: (@MainActor (RollPick, _ gesture: String?) -> Void)?
    var byBeats: (@MainActor () -> Bool)?
    var cleared: (@MainActor (_ gesture: String?) -> Void)?
    /// A hold's clear cancelled; a pointer that cannot scroll moved off the selection before the hold (roll-strip-gesture.ts).
    var gestureCancelled: (@MainActor (String) -> Void)?
    var holdHinted: (@MainActor () -> Void)?
    var spacePressed: (@MainActor () -> Void)?
    /// The playhead moved on the roll: to a tick, and with `play` a tap that plays from there.
    var playheadMoved: (@MainActor (_ tick: Double, _ play: Bool) -> Void)?
    /// A lane's playhead taken, dragged or let go by its handle (#495 UX-08): the player runs the model (PlayheadDrag.swift).
    var playheadGestured: (@MainActor (PlayheadGesture) -> Void)?
    /// A note moved, added or taken out with the note editor on.
    var noteEdited: (@MainActor (RollNoteEdit) -> Void)?
    /// Selection by where you touch (#601): notes a box, a lasso or a tap picked in Select, with
    /// how they change the selection and the gesture for its history.
    var notesPicked: (@MainActor (RollNotesPick) -> Void)?
    /// A span of time the place rule drew in Select (v0.6.4): the one selection, exactly as drawn on the grid.
    var spanPicked: (@MainActor (RollSpan) -> Void)?
    /// Picked notes dragged in Select: the first step opens the note editor's draft, and where they were let go is its edits.
    var notesMoveBegan: (@MainActor () -> Void)?
    var notesMoved: (@MainActor ([RollNoteEdit]) -> Void)?
    /// How Select picks notes on the roll: «Рамка | Лассо» in its head (RollPickShape), kept on the device.
    @Published var pickShape: RollPickShape = .saved() {
        didSet {
            guard pickShape != oldValue else { return }
            pickShape.keep()
            sendShape()
        }
    }

    let webView: WKWebView
    /// The page in the web view (Platform/RollPage.swift), the one way in and out; a scenario test puts a recording one here.
    var page: RollPage
    /// Where the roll is on screen, as the score screen has it (RollPlace.shown): the one place whose holder has the web view
    /// (#495 BUG-01). Not published, so setting it renders nothing again; the new place's holder takes the web view at once.
    var place: RollPlace? {
        didSet {
            if place != oldValue { RollHolder.placeChanged(self) }
        }
    }
    private let text = UIText.current
    private var pageReady = false
    /// The page loaded again if iPadOS ends the web view's process (WebContentWatch).
    private var contentWatch: WebContentWatch?
    private var loaded = false
    private var piece: OpenPiece?
    /// The piece whose notes the roll shows: its notes loaded again keep the roll's zoom and view (#495 BUG-04).
    private var shownPiece: Int32?
    private var dark = false
    private var shownSelection: RollShownSelection?
    /// The tuplet blocks the score's page read (v0.6.4), which the roll's selection grid never splits.
    private var shownTuplets: [[String: Double]] = []
    private var shownHighlight: [RollLitPlace] = []
    /// The rhythm of two hands shown in the roll's place (`showRhythm`); nil while the roll itself shows.
    private var shownRhythm: (hands: RhythmHandsAnswer, labels: [String: String])?
    /// Where the player was last said to be (`position`): a load sends it again, so the roll's first load, which comes
    /// after the screen told it, and a page loaded again draw the black playhead where the music is (v1.4 b-1).
    private var shownPosition: (tick: Double, playing: Bool, label: String, looping: Bool)?
    /// The lanes of version 0.5.2 (#479 item 25): one position, the loop strip and the whole piece; under the modes, not in focus.
    private var lanesOn = false
    /// The note editor as last shown: on or off, its tool and the note picked. Published, as `sendEditor` changes it whenever
    /// `shownMode` changes: what reads that mode is told, the shelf's Undo of the note edits (`ShelfHistory`).
    @Published private var editor = RollEditorShown()
    /// The note editor's state as the score has it; nil while it is closed.
    private var editorState: NoteEditorState?
    /// Who edits and who moves the roll, as last told (RollInput).
    private var input: [String: Any] = [:]
    /// The bar's Pen (#511 4.1): while it is on, the Pencil changes no selection on the roll.
    var penOn = false {
        didSet { if penOn != oldValue { applyInput() } }
    }
    /// The bar's tool (RollInput.barTool, #543 2–4): only Select changes the selection on the roll, and in Navigate a long
    /// press puts the playhead where it is held.
    var barTool: InputRules.Tool = .navigate {
        didSet { if barTool != oldValue { applyInput() } }
    }
    /// How the notes were named when the roll was loaded: "auto", "letters" or "syllables" (the setting "notes.naming").
    private var naming = "auto"

    override init() {
        ProbeCounts.shared.add("roll")
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        webView = WKWebView(frame: .zero, configuration: configuration)
        page = RollPage(webView)
        super.init()
        webView.configuration.userContentController.add(RollMessageRelay(self), name: "roll")
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        let watch = WebContentWatch(phase: "roll") { [weak self] in self?.pageLost() }
        contentWatch = watch
        webView.navigationDelegate = watch
        webView.load(URLRequest(url: BundleSchemeHandler.url("Web/roll.html")))
    }

    /// The web view's process ended: the roll is loaded again in full, the view kept, once its page is ready.
    private func pageLost() {
        pageReady = false
        loaded = false
    }

    deinit {
        ProbeCounts.shared.add("roll", -1)
    }

    /// Shows a piece's notes; again when the appearance changes.
    func show(_ piece: OpenPiece, dark: Bool) {
        if self.piece?.id == piece.id && loaded {
            if self.dark != dark {
                self.dark = dark
                Task { await page.theme(dark: dark) }
            }
            return
        }
        self.piece = piece
        self.dark = dark
        if pageReady { Task { await load() } }
    }

    /// How many semitones from the written notes the roll shows the notes, and names them (the key shown, v1.10, as the
    /// screen tells it): another loads them again, keeping the zoom, the view and the selection, as a note edited does.
    var semitones = 0 {
        didSet { if oldValue != semitones { notesChanged() } }
    }

    /// The notes closed (v1.18, `ClosedNotes.hiddenOnRoll`): the roll shows none of them, loaded again without them, its
    /// zoom, view and selection kept, as for a note edited.
    var hidden: Set<String> = [] {
        didSet { if oldValue != hidden { notesChanged() } }
    }

    /// The piece's notes changed (bars of another version taken into the score or restored, 0022): the roll loads them again.
    func notesChanged() {
        guard loaded else { return }
        Task { await load() }
    }

    /// Where the player is: the roll marks the keys sounding and keeps the playhead in view. With the lanes, also the place as
    /// bar.beat for the whole-piece strip and whether the selection loops (Цикл).
    func position(_ tick: Double, playing: Bool, label: String = "", looping: Bool = false) {
        shownPosition = (tick, playing, label, looping)
        guard loaded else { return }
        Task { await page.position(tick, playing: playing, label: label, looping: looping) }
    }

    /// The lanes of version 0.5.2 on or off (#479 item 25): on under the modes outside phrase focus.
    func lanes(_ on: Bool) {
        guard on != lanesOn else { return }
        lanesOn = on
        guard loaded else { return }
        Task { await page.lanes(on) }
    }

    /// The selection, shaded with its notes lit, and the span that loops; nil for none.
    func showSelection(_ selection: ScoreSelection?, loop: Range<Double>?) {
        // Chosen by notes (#601, `picked`): the roll rings them, and a drag of one moves them.
        let shown = RollShownSelection(selected: selection.map { .init(start: $0.onset, end: $0.end, ids: $0.noteIds, picked: $0.picked) }, loop: loop)
        shownSelection = shown
        guard loaded else { return }
        Task { await page.selection(shown) }
    }

    /// The tuplet groups as blocks ({start, end} in ticks, the score's page read them, v0.6.4): the roll's selection grid
    /// has no line inside one, as the score's has none.
    func tuplets(_ spans: [[String: Double]]) {
        shownTuplets = spans
        guard loaded else { return }
        Task { await page.tuplets(spans) }
    }

    /// Binds the roll to the passage Expand shows (#521 19), or lets it go (nil): bound, it lays the passage across itself,
    /// moves only within it, changes no selection and edits no notes; let go, its zoom, its view and Edit notes are as they
    /// were before (#521 17).
    func bind(_ span: Range<Double>?) {
        guard span != passage else { return }
        passage = span
        sendEditor()
        guard loaded else { return }
        Task { await sendPassage() }
    }

    private func sendPassage() async {
        await page.passage(passage)
    }

    /// The rhythm of two hands as one strip in the roll's place (2.0 stage 3, brief 4.4.13: music-core's `rhythm.hands`,
    /// with the strip's words: "right", "left" and "aria"), or the roll again (nil). Kept, so a page loaded again shows it.
    func showRhythm(_ hands: RhythmHandsAnswer?, labels: [String: String] = [:]) {
        guard hands != shownRhythm?.hands else { return }
        shownRhythm = hands.map { ($0, labels) }
        guard loaded else { return }
        Task { await sendRhythm() }
    }

    private func sendRhythm() async {
        await page.rhythm(shownRhythm?.hands, labels: shownRhythm?.labels ?? [:])
    }

    /// The note editor open, with its tool and the note picked, or closed (nil), when the roll goes back to Navigate. A press
    /// on the notes edits them in Edit notes only (#479 item 23).
    func showEditor(_ state: NoteEditorState?) {
        editorState = state
        if state == nil { mode = .navigate }
        sendEditor()
    }

    private func sendEditor() {
        let shown = RollEditorShown(on: shownMode == .edit, tool: editorState?.tool ?? "move", picked: editorState?.picked)
        // Published only when it changes: the score's screen observes the roll, and an unchanged editor redraws nothing.
        if editor != shown {
            editor = shown
        }
        applyInput()
        guard loaded else { return }
        Task { await page.edit(shown) }
    }

    /// Who edits and who moves the roll (RollInput, #479 item 23): again when the mode changes and when the app comes back,
    /// as the iPad's setting «Only draw with Apple Pencil» may have changed.
    func applyInput() {
        input = pageInput()
        guard loaded else { return }
        let data = input
        Task { await page.input(data) }
    }

    /// What the roll is told of who does what (RollInput.page), with selection by where you touch (#601): whether a stylus
    /// is used, so a finger beside it moves the roll (RollPlaceInput).
    private func pageInput() -> [String: Any] {
        RollPlaceInput(stylus: InkInput.stylusPreferred)
            .added(to: RollInput(stylus: InkInput.stylusPreferred, mode: shownMode, penOn: penOn, tool: barTool).page)
    }

    private func sendShape() {
        guard loaded else { return }
        let by = pickShape.rawValue
        Task { await page.shape(by) }
    }

    /// The zoom controls' steps (#479 item 23): the time or the pitch, +1 in and −1 out, Fit, or Zoom Out (#521 2.2).
    enum ZoomAxis: String {
        case time, pitch, fit, overview
    }

    func zoomStep(_ axis: ZoomAxis, _ direction: Int) {
        guard loaded else { return }
        Task { await page.zoom(axis.rawValue, direction) }
    }

    /// The places of the fact chosen in Insights, lit on the roll as on the score; none clears them.
    func highlight(_ places: [Fact.Place]) {
        shownHighlight = places.map { RollLitPlace(onset: $0.onset, end: $0.end, noteIds: $0.noteIds) }
        guard loaded else { return }
        let shown = shownHighlight
        Task { await page.highlight(shown) }
    }

    /// The settings changed: the names and the colouring follow, and the roll is loaded again for another naming.
    func settingsChanged() {
        let settings = DeviceSettings.shared
        let names = settings.isOn("roll.noteNames")
        if noteNames != names { noteNames = names }
        // Selection by where you touch turned on or off (#601).
        applyInput()
        guard loaded else { return }
        if settings["notes.naming"] != naming {
            Task { await load() }
        } else if settings["roll.colour"] != colourBy {
            Task {
                let chosen = await page.colour(settings["roll.colour"])
                if let chosen { colourBy = chosen }
            }
        }
    }

    /// The next colour scheme that tells the notes apart.
    func nextColour() {
        guard loaded else { return }
        Task {
            if let by = await page.nextColour() { colourBy = by }
        }
    }

    fileprivate func pageDidLoad() {
        pageReady = true
        ProbeCounts.shared.mark("rollready")
        if piece != nil { Task { await load() } }
    }

    /// What the page posted (RollPage.swift decodes it), in the order of `RollEvent.Kind`.
    fileprivate func received(_ events: [RollEvent]) {
        for event in events where !receivedSelection(event) {
            receivedOther(event)
        }
    }

    /// The selection on the roll: bars or a span chosen, notes picked (#601), cleared, a hold's clear cancelled and its hint;
    /// false for another event.
    private func receivedSelection(_ event: RollEvent) -> Bool {
        switch event {
        case .range(let range): picked?(RollPick(range, byBeats: byBeats?() ?? false), range.gesture)
        case .cleared(let gesture): cleared?(gesture)
        case .gestureCancelled(let gesture): gestureCancelled?(gesture)
        case .holdHint: holdHinted?()
        case .span(let span): spanPicked?(span)
        case .notes(let picked): notesPicked?(picked)
        default: return false
        }
        return true
    }

    /// The zoom reported, Space, the playhead, and notes edited or picked notes moved (the draft opens at the first step).
    private func receivedOther(_ event: RollEvent) {
        switch event {
        case .zoom(let read): if read != zoom { zoom = read }
        case .space: spacePressed?()
        case .seek(let tick, let play): playheadMoved?(tick, play)
        case .drag(let fields): if let gesture = PlayheadGesture(message: fields) { playheadGestured?(gesture) }
        case .edit(let made): noteEdited?(made)
        case .moveBegan: notesMoveBegan?()
        case .moved(let edits): notesMoved?(edits)
        default: break
        }
    }

    private func load() async {
        guard let piece else { return }
        let id = piece.id
        let settings = DeviceSettings.shared
        naming = settings["notes.naming"]
        if !settings.values.isEmpty, noteNames != settings.isOn("roll.noteNames") { noteNames = settings.isOn("roll.noteNames") }
        let named: [String: Any] = naming == "letters" || naming == "syllables" ? ["naming": naming] : [:]
        let fields = KeyChoice.fields(named, moved: semitones)
        let asked = fields.isEmpty ? nil : facadeRequest(fields)
        let answer = await PieceCore(piece: id).roll(asked)
        guard let roll = answer.value?.without(hidden) else {
            problem = answer.message ?? "music-core gave no piano roll."
            return
        }
        // The same piece's notes again (a note edited, a version taken in, another naming) keep the zoom and the view (BUG-04); back from the PDF, the roll's first load takes the frame the player left (#511 10).
        let frame = RollFrameHandoff.take(for: id) as? [String: Double]
        do {
            let shown = try await page.load(
                roll: roll, labels: Self.labels(text), noteNames: noteNames, dark: dark, colourBy: settings["roll.colour"], keep: shownPiece == id, frame: frame
            )
            colourBy = shown.colourBy
            canChangeColour = shown.canChangeColour
            problem = nil
            loaded = true
            shownPiece = id
            if lanesOn {
                await page.lanes(true)
            }
            if let shownPosition {
                await page.position(shownPosition.tick, playing: shownPosition.playing, label: shownPosition.label, looping: shownPosition.looping)
            }
            if !shownTuplets.isEmpty {
                await page.tuplets(shownTuplets)
            }
            if let shownSelection {
                await page.selection(shownSelection)
            }
            if !shownHighlight.isEmpty {
                await page.highlight(shownHighlight)
            }
            if editor.on {
                await page.edit(editor)
            }
            input = pageInput()
            await page.input(input)
            sendShape()
            if passage != nil {
                await sendPassage()
            }
            if shownRhythm != nil {
                await sendRhythm()
            }
        } catch {
            problem = error.localizedDescription
        }
    }

    /// The roll's zoom and view now (Web/roll.js `frame`), for the "Notes" view; nil before the roll first drew.
    func frame() async -> [String: Double]? {
        await page.frame()
    }

    /// The roll's own words, from the web app's string files (`roll.js.*`), as the web app passes them.
    static func labels(_ text: UIText) -> [String: String] {
        let names = [
            "track", "trackVoice", "trackVoiceNamed", "noVoice", "rightHand", "leftHand", "noHand", "rollAria", "scrollAria", "keysAria",
            "legendVariation", "legendHighlight", "legendInferred", "legendCheck", "zoomGroup", "zoomIn", "zoomOut", "zoomLevel", "fit", "fitHint", "overview", "overviewHint",
            "playhead", "playheadAt",
        ]
        var labels = Dictionary(uniqueKeysWithValues: names.map { ($0, text["roll.js.\($0)"]) })
        // The iPad's roll is read by touch (#338): a screen reader hears how, not the web roll's mouse and keyboard.
        labels["rollAria"] = text["roll.ipad.rollAria"]
        return labels
    }
}

/// Passes the roll's messages on without the web view keeping the controller alive.
private final class RollMessageRelay: NSObject, WKScriptMessageHandler {
    weak var controller: RollController?

    init(_ controller: RollController) {
        self.controller = controller
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.body as? String == "ready" {
            MainActor.assumeIsolated { controller?.pageDidLoad() }
        } else if let body = message.body as? [String: Any] {
            MainActor.assumeIsolated { controller?.received(RollEvent.events(in: body)) }
        }
    }
}

/// The roll's one web view, in the drawer or over the card in focus. Each place gets a holder of its own that the web view
/// fills at every layout, so it takes the place's size whenever the iPad turns (#338). Only the holder of the place shown
/// has the web view (RollPlace.holder, #495 BUG-01): Expand hands it from the drawer to the card once, while the drawer is
/// still sliding away, and no SwiftUI update moves it again. Before, each update of each holder took it: while the music
/// played (an update about thirty times a second) the drawer going and the card coming passed it back and forth on every
/// update, each move resizing the roll, refitting it and sending a new zoom, which updated both holders again.
struct ScoreRollView: UIViewRepresentable {
    @ObservedObject var roll: RollController
    let place: RollPlace

    func makeUIView(context: Context) -> RollHolder {
        let holder = RollHolder(roll: roll, place: place)
        holder.claim()
        return holder
    }

    func updateUIView(_ holder: RollHolder, context: Context) {
        holder.claim()
    }

    /// All the room it is offered, never the size the web view kept from its last place.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: RollHolder, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height, width.isFinite, height.isFinite else { return nil }
        return CGSize(width: width, height: height)
    }
}

/// A place the roll's web view fills: its bounds, on every layout. Of the holders, the newest of the place shown has the web
/// view; a holder that is going, or of another place, never takes it.
final class RollHolder: UIView {
    private static let all = NSHashTable<RollHolder>.weakObjects()
    /// How many holders were made: each one's number, so the newest of a place is known.
    private static var made = 0
    private weak var roll: RollController?
    private let webView: WKWebView
    private let place: RollPlace
    private let number: Int

    init(roll: RollController, place: RollPlace) {
        self.roll = roll
        webView = roll.webView
        self.place = place
        Self.made += 1
        number = Self.made
        super.init(frame: .zero)
        Self.all.add(self)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// Takes the web view when this is the holder of the place shown and does not have it yet; else changes nothing.
    func claim() {
        guard webView.superview !== self, let roll, Self.holder(of: roll) === self else { return }
        addSubview(webView)
        setNeedsLayout()
    }

    /// The place shown changed: its holder takes the web view, when it is made already; else it takes it as it is made.
    static func placeChanged(_ roll: RollController) {
        holder(of: roll)?.claim()
    }

    private static func holder(of roll: RollController) -> RollHolder? {
        let holders = all.allObjects.filter { $0.roll === roll }
        let newest = RollPlace.holder(for: roll.place, among: holders.map { (place: $0.place, made: $0.number) })
        return holders.first { $0.number == newest }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if webView.superview === self {
            webView.frame = bounds
        }
    }
}
