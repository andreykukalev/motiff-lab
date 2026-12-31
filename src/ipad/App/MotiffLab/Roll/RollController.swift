import SwiftUI
import WebKit

/// The falling notes on the keyboard (brief 4.4.9; Scripts/roll/falling-notes.ts) on canvas in a web view of its own
/// (Web/roll.html), as the score is, and in their place the two hands' rhythm (RollRhythmStrip). music-core gives the
/// notes (`roll`). Swift tells the page where the player is, which stretch sounds, its tempo and whether the notes' names show; what the
/// musician does on it comes back here: the lanes led under the line of the sound, a lane tapped, a key pressed, Space,
/// and how much is in view, which `zoom` keeps for the controls Swift draws. What it is told is kept and told again when
/// the page loads, the first time or after iPadOS ended its process.
@MainActor
final class RollController: NSObject, ObservableObject {
    /// What is in view, as the page last reported it; nil until it has.
    @Published private(set) var zoom: RollZoom?
    /// Why the last load did not show the notes (music-core gave none, the page refused them); nil once a load has.
    @Published private(set) var problem: String?
    /// Whether the page holds the piece's notes, each load anew; published for what tells the page again on a load
    /// (RollRhythmStrip).
    @Published private(set) var loaded = false
    /// Whether no notes show because their load failed: the lanes' place says so and offers to try again (`reload`).
    var failed: Bool { problem != nil && !loaded }
    /// The notes shown, for what sounds at a place (VoiceOver); nil before the first load.
    private(set) var notes: RollAnswer?

    /// What the musician does on the page.
    var playheadMoved: (@MainActor (_ tick: Double) -> Void)?
    var playheadGestured: (@MainActor (PlayheadGesture) -> Void)?
    /// The empty paper round the lanes touched, as the notes' (`ScoreController.paperTapped`).
    var blankTapped: (@MainActor () -> Void)?
    var keyPressed: (@MainActor (_ pitch: Int, _ down: Bool) -> Void)?
    var spacePressed: (@MainActor () -> Void)?

    let webView: WKWebView
    /// The page in the web view (Platform/RollPage.swift), the one way in and out.
    let page: RollPage
    /// The page loaded again if iPadOS ends the web view's process (WebContentWatch).
    private var contentWatch: WebContentWatch?
    private var pageReady = false
    /// What the page shows and is told again on a load.
    private(set) var shown = RollShown()
    private var held = RollHeld()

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
        let watch = WebContentWatch(phase: "roll") { [weak self] in
            self?.pageLost()
            return true
        }
        contentWatch = watch
        webView.navigationDelegate = watch
        loadPage()
    }

    private func loadPage() {
        webView.load(URLRequest(url: BundleSchemeHandler.url("Web/roll.html")))
    }

    /// Another piece takes the screen, and the page gives its memory back; or it is wanted again, and shows what it was told last.
    func rests(_ on: Bool) {
        guard let contentWatch, on != contentWatch.rests else { return }
        contentWatch.rests = on
        guard on else { return loadPage() }
        pageLost()
        webView.loadHTMLString("", baseURL: nil)
    }

    /// The web view's process ended: what was held on its page is let go, as the page can no longer say so, and the notes
    /// are loaded again once its page is ready (E-fall-5).
    func pageLost() {
        pageReady = false
        loaded = false
        for pitch in held.keys { keyPressed?(pitch, false) }
        if held.lanes { playheadGestured?(.release) }
        held = RollHeld()
    }

    deinit {
        ProbeCounts.shared.add("roll", -1)
    }

    /// Shows a piece's notes `semitones` from the written ones (the key shown); the same notes again only take the
    /// appearance.
    func show(_ piece: Int32, semitones: Int, hand: PlayerHands, dark: Bool) {
        let before = shown
        shown.piece = piece
        shown.hand = hand
        shown.semitones = semitones
        let same = shown.sameNotes(as: before)
        let turned = shown.dark != dark
        shown.dark = dark
        if !same || !loaded {
            if pageReady { Task { await load() } }
        } else if turned {
            Task { await page.theme(dark: dark) }
        }
    }

    /// The notes are changed by hand, or only played (nil); those of a piece on its way (`with`) are told with its notes, so none jumps back meanwhile.
    func edit(_ edit: RollEdit?, with notesToCome: Bool = false) {
        shown.edit = edit
        guard loaded, !notesToCome else { return }
        Task { await page.edit(edit, names: notes?.keyNames ?? []) }
    }

    /// Loads the notes again: after a load that failed, or with their names written another way.
    func reload() {
        if pageReady { Task { await load() } }
    }

    /// Where the player is, and when it was there (CACurrentMediaTime), which the page needs to go on between two reports.
    func position(_ place: RollPosition) {
        shown.position = place
        guard loaded else { return }
        Task { await page.position(place) }
    }

    /// The stretch that sounds, round and round or `once`, which falls onto the keys, and where the place in it begins
    /// (`from`; nil: at its start); nil for none.
    func bind(_ span: Range<Double>?, once: Bool = false, from: Double? = nil) {
        guard span != shown.passage || once != shown.once || from != shown.from else { return }
        shown.passage = span
        shown.once = once
        shown.from = from
        guard loaded else { return }
        Task { await page.passage(span, once: once, from: from) }
    }

    /// Whether the notes' names are written on the lanes.
    func showNames(_ named: Bool) {
        guard named != shown.named else { return }
        shown.named = named
        guard loaded else { return }
        Task { await page.names(shown: named) }
    }

    /// The tempo it sounds at now, in ticks a second, by which «Авто» shows a few seconds ahead.
    func tempo(_ ticksPerSecond: Double) {
        guard ticksPerSecond != shown.tempo else { return }
        shown.tempo = ticksPerSecond
        guard loaded else { return }
        Task { await page.tempo(ticksPerSecond) }
    }

    func step(_ step: RollZoomStep) {
        guard loaded else { return }
        Task { await page.zoom(step) }
    }

    fileprivate func pageDidLoad() {
        pageReady = true
        ProbeCounts.shared.mark("rollready")
        Task { await load() }
    }

    /// What the page posted (RollEvent.swift decodes it).
    func received(_ events: [RollEvent]) {
        for event in events {
            switch event {
            case .zoom(let read): if read != zoom { zoom = read }
            case .space: spacePressed?()
            case .seek(let tick): playheadMoved?(tick)
            case .blank: blankTapped?()
            case .drag(let fields):
                guard let gesture = PlayheadGesture(message: fields) else { continue }
                held.lanes = gesture != .release
                playheadGestured?(gesture)
            case .key(let pitch, let down):
                if down { held.keys.insert(pitch) } else { held.keys.remove(pitch) }
                keyPressed?(pitch, down)
            case .edit(let asked): shown.edit?.heard(asked)
            }
        }
    }

    private func load() async {
        let asked = shown
        guard let piece = asked.piece else { return }
        let answer = await PieceCore(piece: piece).roll(facadeRequest(KeyChoice.fields([:], moved: asked.semitones)))
        // Other notes asked for while music-core answered, or the page took these: their own load shows them.
        guard asked.sameNotes(as: shown) else { return }
        guard let roll = answer.value?.of(asked.hand) else {
            problem = answer.message ?? "music-core gave no notes for the lanes."
            return
        }
        do {
            try await page.load(roll, dark: shown.dark)
            guard asked.sameNotes(as: shown) else { return }
            notes = roll
            problem = nil
            loaded = true
            await tellAgain()
        } catch {
            problem = error.localizedDescription
        }
    }

    private func tellAgain() async {
        await page.names(shown: shown.named)
        await page.edit(shown.edit, names: notes?.keyNames ?? [])
        if let tempo = shown.tempo { await page.tempo(tempo) }
        await page.passage(shown.passage, once: shown.once, from: shown.from)
        if let position = shown.position { await page.position(position) }
    }
}

/// What the lanes show, kept by their controller for the page's next load.
struct RollShown {
    var piece: Int32?
    var semitones = 0
    /// Whose notes the lanes show.
    var hand = PlayerHands.both
    var dark = false
    var passage: Range<Double>?
    var named = true
    var tempo: Double?
    var once = false
    var from: Double?
    var position: RollPosition?
    var edit: RollEdit?

    func sameNotes(as other: RollShown) -> Bool { piece == other.piece && semitones == other.semitones && hand == other.hand }
}

/// What the musician holds on the page: the keys pressed, and whether the lanes are led.
private struct RollHeld {
    var keys: Set<Int> = []
    var lanes = false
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
