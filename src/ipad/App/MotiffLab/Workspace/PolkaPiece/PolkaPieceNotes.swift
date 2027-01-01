import SwiftUI
import WebKit

/// The notes at the width the screen leaves them (kit rules, «Без открытой панели ноты занимают всю ширину»): the score's
/// one web view (ScoreController), shown with the piece as it opens, on a page that is white in both themes, never engraved
/// again for a mark. For VoiceOver (kit rules, «Ручки места не лежат внутри картинки нот: для VoiceOver картинка нот одна,
/// ручки и такты отдельные элементы») the notes are one element, «Ноты» (`PolkaSheetElement`), whose actions do what the
/// gestures do; the bars in view are elements of their own over their bars, each chosen or made the sound's start by its actions; the musician's
/// phrases are buttons over the bar each starts in («Фраза 2, такты 5–8»), the chosen phrase's parts beside its own, which
/// choose them as a tap on a number or a letter does, and the named places and the notes in words beside them (PolkaPlaceNameElements, PolkaNoteElements); the labelled places are buttons beside them, with their menu's
/// actions (PolkaPieceLabelElements); while the pencil's boundary tool is on, the boundaries stand in
/// their place, each taken away by its action or moved a bar at a time, a bar's action sets one before it, and at the
/// piece's last barline a button sets the one that closes the last phrase while the piece is unmarked there; the place's two
/// edges stand over their handles, adjustable a bar at a time; the sound's cursor over its line is adjustable too. Under a recording
/// of the piece (`spoken` false) none of these elements is built: the notes are not on the screen.
struct PolkaPieceNotes: View {
    /// A bar in view as VoiceOver has it: its start, its printed number and where it is drawn in the notes' view.
    struct SpokenBar: Identifiable, Equatable {
        let id: Double
        let number: Int
        let frame: CGRect

        /// «такт 5», «затакт».
        func words(_ text: UIText) -> String { barsText(number, number, text) }
    }

    /// An own phrase or part in view as VoiceOver has it: over the bar it starts in.
    struct SpokenPhrase: Identifiable {
        let id: String
        let place: PhrasePlace
        let frame: CGRect
    }

    /// A boundary in view while the pencil's tool is on: where it stands, whether it is a part's, the bar it closes.
    struct SpokenBoundary: Identifiable {
        let id: Double
        let part: Bool
        let after: Int
        let frame: CGRect

        /// «Граница фразы после такта 8», inside a bar with its beat as a place's end is said, «после такта 4, доли 2»
        /// (E-edge-1, E-edge-7); by the bar it closes alone before the beats are read.
        func words(in beats: BarBeats, _ text: UIText) -> String {
            text.format(part ? "polkaPiece.pencil.boundary.part" : "polkaPiece.pencil.boundary.after",
                        (beats.address(before: id) ?? BarSpan(after, after)).afterWords(text))
        }
    }

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController
    /// Observed for the pencil's boundary tool (`PhraseSignsModel.tool`): the boundaries are spoken while it is on.
    @ObservedObject var signs: PhraseSignsModel
    /// What of the notes read from a PDF is in doubt: a bar's element says so and opens the PDF there.
    @ObservedObject var doubts: ScoreDoubts
    /// Whether VoiceOver has the notes' elements: not while another screen of the piece covers the notes.
    let spoken: Bool
    /// «Все места «…»» of a labelled place's element: the library's list of the label's places; nil with no way there.
    let allLabelPlaces: ((String) -> Void)?
    @StateObject private var spokenBars: PolkaSpokenBars

    init(session: PolkaPieceSession, spoken: Bool, allLabelPlaces: ((String) -> Void)? = nil) {
        self.session = session
        selection = session.score.selectionModel
        score = session.score
        signs = session.score.phraseSigns
        doubts = session.score.doubts
        self.spoken = spoken
        self.allLabelPlaces = allLabelPlaces
        _spokenBars = StateObject(wrappedValue: PolkaSpokenBars(score: session.score, player: session.player))
    }

    private var text: UIText { session.text }
    private var bars: [SpokenBar] { spokenBars.bars }

    /// Whether the elements over the sheet are wanted: VoiceOver runs or, in a Debug build, the walk asks for them.
    static var speaks: Bool {
        #if DEBUG
        if ScreensHook.spoken { return true }
        #endif
        return UIAccessibility.isVoiceOverRunning
    }

    var body: some View {
        PolkaPieceWebView(score: session.score, piece: session.piece)
            .background(PolkaColor.page)
            .accessibilityHidden(true)
            .overlay { PolkaSheetPicture(rest: score.rest) }
            .overlay { if spoken { elements } }
            .overlay { if spoken { PolkaStylusOver(text: text, stylus: score.stylus, pen: score.penModel, panels: session.tools.panels) } }
            .onReceive(session.$playing.dropFirst()) { if $0 { score.stylus.soundStarts() } }
            .onAppear { spokenBars.follow(Self.speaks) }
            .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)) { _ in
                spokenBars.follow(Self.speaks)
            }
    }

    /// What VoiceOver reads in the notes' place, in this order: the notes, the bars in view, the place's start and end, the
    /// sound's cursor.
    private var elements: some View {
        let handles = score.ink.handles()
        return ZStack(alignment: .topLeading) {
            PolkaSheetElement(session: session, pages: score.pages.count > 0 ? session.pagesInView : "", panels: session.tools.panels,
                              wayBack: session.wayBack)
            ForEach(bars) { bar in spoken(bar) }
            if signs.tool {
                ForEach(spokenBoundaries) { boundary in spoken(boundary) }
                if let rest = selection.phrases?.unmarked, let last = bar(holding: rest.upperBound - 1) { closing(at: rest.upperBound, of: last) }
            } else {
                ForEach(spokenPhrases) { phrase in spoken(phrase) }
                PolkaPlaceNameElements(bookmarks: session.phrases.bookmarks, kept: session.phrases.bookmarks.kept, bar: bar(holding:))
                PolkaStandingTryElements(drafts: session.tools.drafts, standing: session.tools.drafts.standing, text: text, bar: bar(holding:))
                PolkaNoteElements(session: session, marks: score.marksModel, bar: bar(holding:))
                PolkaPieceLabelElements(session: session, labels: session.labels, signs: score.labelSigns, all: allLabelPlaces)
            }
            if let place = selection.selection {
                let address = session.address(of: place)
                edge(text["polkaPiece.start"], at: address.firstWords(text), start: true, over: handles.first)
                edge(text["polkaPiece.end"], at: address.lastWords(text), start: false, over: handles.count > 1 ? handles.last : nil)
            }
            PolkaSoundCursorElement(session: session, player: session.player, signs: signs, score: score)
        }
        .accessibilityElement(children: .contain)
    }

    /// A bar in view: «такт 5», the pickup «затакт», chosen as the place or made the sound's start by its
    /// actions; with the pencil's boundary tool on, a boundary is set before it by one more (not before the piece's first bar, where the first
    /// phrase starts).
    @ViewBuilder private func spoken(_ bar: SpokenBar) -> some View {
        let element = Color.clear
            .frame(width: bar.frame.width, height: bar.frame.height)
            .offset(x: bar.frame.minX, y: bar.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(doubts.words(bar.words(text), bar: bar.number))
            .accessibilityAction(named: text["polkaPiece.bar.choose"]) { session.chooseBar(bar.number) }
            .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.player.apply(.place(bar.id)) }
            .modifier(PolkaToolsBar(chords: session.tools.chords, trace: session.tools.trace, phrases: selection.phrases, bar: bar.number, tick: bar.id,
                                    text: text))
            .modifier(PolkaHidingBar(hiding: session.tools.hiding, bar: bar.number, ticks: session.player.barBeats.span(bars: bar.number...bar.number),
                                     text: text))
            .modifier(PolkaLabelMoveBar(signs: score.labelSigns, bar: bar.id, text: text))
            .accessibilityActions {
                if score.penRefusal == nil {
                    Button(text["polkaPiece.note.here"]) { session.player.barBeats.span(bars: bar.number...bar.number).map(score.startNote) }
                }
            }
        if signs.tool, bar.id > 0 {
            element.accessibilityAction(named: text["polkaPiece.pencil.boundary.here"]) { session.phrases.editBoundary(.set(bar.id)) }
        } else if let page = doubts.page(ofBar: bar.number) {
            element.accessibilityAction(named: text["polkaPdf.doubt.open"]) { doubts.open(page) }
        } else {
            element
        }
    }

    /// The bar in view that holds `tick`; nil while it is out of view.
    private func bar(holding tick: Double) -> SpokenBar? {
        let number = session.player.barNumber(at: tick)
        return bars.last { $0.id <= tick && $0.number == number }
    }

    /// The phrases in view, and the chosen phrase's parts beside its own element.
    private var spokenPhrases: [SpokenPhrase] {
        let units = selection.phrases?.units ?? []
        let chosen = session.phrases.place?.unit.number
        let parts = units.filter { $0.number == chosen }.flatMap { unit in unit.parts.map { PhrasePlace(unit: unit, part: $0) } }
        let side = PolkaSize.touchMin
        return (units.map { PhrasePlace(unit: $0) } + parts).compactMap { place in
            guard let bar = bar(holding: place.ticks.lowerBound) else { return nil }
            let left = bar.frame.minX + (place.part == nil ? 0 : side)
            return SpokenPhrase(id: place.number, place: place, frame: CGRect(x: left, y: bar.frame.minY - side, width: side, height: side))
        }
    }

    /// An own phrase or part: «Фраза 2, такты 5–8», a button that chooses it as the place.
    private func spoken(_ phrase: SpokenPhrase) -> some View {
        Color.clear
            .frame(width: phrase.frame.width, height: phrase.frame.height)
            .offset(x: phrase.frame.minX, y: phrase.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(phrase.place.spoken(in: session.player.barBeats, text))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { session.phrases.choose(phrase.place) }
    }

    /// The boundaries in view while the pencil's tool is on: each phrase's end, its start where none ends there, and each part's, at the right of the
    /// bar it closes.
    private var spokenBoundaries: [SpokenBoundary] {
        let units = selection.phrases?.units ?? []
        let ends = units.map { (at: $0.end, part: false) } + PiecePhrases.freeStarts(units).map { (at: $0, part: false) }
        let cuts = units.flatMap { unit in unit.parts.dropFirst().map { (at: $0.onset, part: true) } }
        let side = PolkaSize.touchMin
        return (ends + cuts).compactMap { boundary in
            guard let bar = bar(holding: boundary.at - 1) else { return nil }
            let frame = CGRect(x: bar.frame.maxX - side / 2, y: bar.frame.minY, width: side, height: max(bar.frame.height, side))
            return SpokenBoundary(id: boundary.at, part: boundary.part, after: bar.number, frame: frame)
        }
    }

    /// «Поставить границу фразы в конце пьесы», at the last barline while the piece is unmarked after the last
    /// boundary: what a tap of the tool past the last note does, the boundary that closes the last phrase (brief
    /// 4.3.11; Andrei's answer of 22.12).
    private func closing(at end: Double, of last: SpokenBar) -> some View {
        let side = PolkaSize.touchMin
        return Color.clear
            .frame(width: side, height: max(last.frame.height, side))
            .offset(x: last.frame.maxX - side / 2, y: last.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.pencil.boundary.end"])
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { session.phrases.editBoundary(.set(end)) }
    }

    /// A boundary (`SpokenBoundary.words`), taken away by its action, moved to the bar line before or after by
    /// a swipe up or down (what a drag does; music-core refuses a move past its neighbours), the last one also to the
    /// piece's end past the last bar line.
    private func spoken(_ boundary: SpokenBoundary) -> some View {
        let starts = session.player.barNumbers.map(\.start) + [selection.phrases?.unmarked?.upperBound].compactMap { $0 }
        return Color.clear
            .frame(width: boundary.frame.width, height: boundary.frame.height)
            .offset(x: boundary.frame.minX, y: boundary.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(boundary.words(in: session.player.barBeats, text))
            .accessibilityHint(text["polkaPiece.pencil.boundary.hint"])
            .accessibilityAdjustableAction { direction in
                let to = direction == .increment ? starts.first { $0 > boundary.id } : starts.last { $0 < boundary.id }
                if let to { session.phrases.editBoundary(.move(from: boundary.id, to: to)) }
            }
            .accessibilityAction(named: text["polkaPiece.pencil.boundary.remove"]) { session.phrases.editBoundary(.remove(boundary.id)) }
    }

    /// An edge of the place over its handle (where the page reported it): its bar, and inside a bar its beat, read; a swipe up or down moves it a bar
    /// later or earlier, and the named actions do the same.
    private func edge(_ name: String, at place: String, start: Bool, over spot: CGPoint?) -> some View {
        let side = spot == nil ? 0 : PolkaSize.touchMin
        return Color.clear
            .frame(width: side, height: side)
            .offset(x: (spot?.x ?? 0) - side / 2, y: (spot?.y ?? 0) - side / 2)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(place)
            .accessibilityHint(text["polkaPiece.start.hint"])
            .accessibilityAdjustableAction { direction in
                session.moveEdge(start: start, by: direction == .increment ? 1 : -1)
            }
            .accessibilityAction(named: text[start ? "polkaPiece.startEarlier" : "polkaPiece.endEarlier"]) {
                session.moveEdge(start: start, by: -1)
            }
            .accessibilityAction(named: text[start ? "polkaPiece.startLater" : "polkaPiece.endLater"]) {
                session.moveEdge(start: start, by: 1)
            }
    }
}

/// The sound's cursor for VoiceOver (kit «Курсор звука, место и что звучит», 17.12): «Курсор звука», its value the bar it
/// is in («такт 3»), a swipe up or down a bar later or earlier, over its line where the page reported it. It alone
/// observes the player and the line's place, so the notes' other elements are not built again with each position the
/// player reports. The place follows what moves the line on the screen: the page's report of it, and a scroll or zoom of
/// the notes while the sound stands, which the page does not report again (#1053 review).
struct PolkaSoundCursorElement: View {
    let session: PolkaPieceSession
    @ObservedObject var player: Player
    /// Observed for the pencil's boundary tool: with it on, «Разделить здесь» is an action of the cursor inside a phrase (#1446).
    @ObservedObject var signs: PhraseSignsModel
    let score: ScoreController
    /// The line on the screen, in the notes' view.
    @State private var line: HeadGrip?

    var body: some View {
        let text = session.text
        let width = line == nil ? 0 : PolkaSize.touchMin
        let height = line.map { max($0.bottom.y - $0.top.y, PolkaSize.touchMin) } ?? 0
        return Color.clear
            .frame(width: width, height: height)
            .offset(x: (line?.top.x ?? 0) - width / 2, y: line?.top.y ?? 0)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.sound"])
            .accessibilityValue(player.barNumber(at: player.tick).map { barsText($0, $0, text) } ?? "")
            .accessibilityHint(text["polkaPiece.sound.hint"])
            .accessibilityAdjustableAction { direction in
                session.moveSound(by: direction == .increment ? 1 : -1)
            }
            .accessibilityActions {
                if signs.tool, player.state == .stopped, score.selectionModel.phrases?.divides(at: player.tick, onsets: player.noteStarts) == true {
                    Button(text["polkaPiece.pencil.divide"]) { session.phrases.editBoundary(.set(player.tick)) }
                }
            }
            // `$grips` tells a new report before it is kept: placed from what it tells.
            .onReceive(score.drawnPlaces.$grips) { grips in place(score.inView(grips).first) }
            .onReceive(score.webView.scrollView.publisher(for: \.contentOffset)) { _ in followScroll() }
            .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)) { _ in
                followScroll()
            }
    }

    /// The line where the notes' scroll has taken it, while VoiceOver runs (no one else reads this element), so a scroll
    /// without VoiceOver draws nothing more.
    private func followScroll() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        place(score.ink.heads().first)
    }

    private func place(_ now: HeadGrip?) {
        if now != line { line = now }
    }
}

/// The score's web view in the screen: the controller's own, which outlives a turn of the iPad and a panel opened.
struct PolkaPieceWebView: UIViewRepresentable {
    let score: ScoreController
    let piece: OpenPiece

    /// A web view made at launch, so the first piece does not wait for WebKit's process to start (0019).
    @MainActor private static var warm: WKWebView?

    @MainActor static func prewarm() {
        guard warm == nil else { return }
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        view.loadHTMLString("<!doctype html><title></title>", baseURL: nil)
        warm = view
    }

    func makeUIView(context: Context) -> WKWebView {
        score.webView
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        // Out of SwiftUI's update: showing a piece opens the selection's models, whose published values may not change
        // while SwiftUI updates the view.
        let score = self.score, piece = self.piece
        DispatchQueue.main.async { [weak score] in score?.show(piece) }
    }
}

/// The picture of the sheet over its page while that is drawn (ScoreRest), which it gives way to in the kit's time; only where the page has
/// the picture's size.
private struct PolkaSheetPicture: View {
    @ObservedObject var rest: ScoreRest
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { room in
            if let picture = rest.picture, SheetPicture.fits(picture.size, in: room.size) {
                Image(uiImage: picture.image).resizable()
                    .background(PolkaColor.page)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .animation(still ? nil : .easeOut(duration: PolkaMotion.popover), value: rest.picture == nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
