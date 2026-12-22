import SwiftUI
import WebKit

/// The notes at the width the screen leaves them (kit rules, «Без открытой панели ноты занимают всю ширину»): the score's
/// one web view (ScoreController), shown with the piece as it opens and again when the theme changes, never engraved
/// again for a mark. For VoiceOver (kit rules, «Ручки места не лежат внутри картинки нот: для VoiceOver картинка нот одна,
/// ручки и такты отдельные элементы») the notes are one element, «Ноты», its value the pages in view, whose actions do what the gestures do; the bars
/// in view are elements of their own over their bars, each chosen or made the sound's start by its actions; the place's two
/// edges stand over their handles, adjustable a bar at a time; the sound's cursor over its line is adjustable too. Under a recording
/// of the piece (`spoken` false) none of these elements is built: the notes are not on the screen.
struct PolkaPieceNotes: View {
    /// A bar in view as VoiceOver has it: its start, its printed number and where it is drawn in the notes' view.
    struct SpokenBar: Identifiable, Equatable {
        let id: Double
        let number: Int
        let frame: CGRect
    }

    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var score: ScoreController
    let dark: Bool
    /// Whether VoiceOver has the notes' elements: not while another screen of the piece covers the notes.
    let spoken: Bool
    @State private var bars: [SpokenBar] = []
    @State private var voiceOver = UIAccessibility.isVoiceOverRunning

    init(session: PolkaPieceSession, dark: Bool, spoken: Bool) {
        self.session = session
        selection = session.score.selectionModel
        score = session.score
        self.dark = dark
        self.spoken = spoken
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPieceWebView(score: session.score, piece: session.piece, dark: dark)
            .accessibilityHidden(true)
            .overlay { if spoken { elements } }
            .task(id: voiceOver ? score.pages : nil) { await readBars() }
            .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)) { _ in
                voiceOver = UIAccessibility.isVoiceOverRunning
            }
    }

    /// What VoiceOver reads in the notes' place, in this order: the notes, the bars in view, the place's start and end, the
    /// sound's cursor.
    private var elements: some View {
        let handles = score.ink.handles()
        return ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(text["polkaPiece.notes"])
                // The pages in view: said here and in the open strip (Andrei's answer 6 of 21.12).
                .accessibilityValue(score.pages.count > 0 ? session.pagesInView : "")
                .accessibilityHint(text["polkaPiece.notes.hint"])
                .accessibilityIdentifier("ml-notes")
                .accessibilityAction(named: text["pageView.next"]) { session.turn(1) }
                .accessibilityAction(named: text["pageView.previous"]) { session.turn(-1) }
                .accessibilityAction(named: text["polkaPiece.notes.chooseBar"]) { session.chooseSoundBar() }
            ForEach(bars) { bar in spoken(bar) }
            if let place = selection.selection {
                edge(text["polkaPiece.start"], bar: place.firstBar, start: true, at: handles.first)
                edge(text["polkaPiece.end"], bar: place.lastBar, start: false, at: handles.count > 1 ? handles.last : nil)
            }
            PolkaSoundCursorElement(session: session, player: session.player, score: score)
        }
        .accessibilityElement(children: .contain)
    }

    /// A bar in view: «Такт 5», chosen as the place or made the sound's start by its actions.
    private func spoken(_ bar: SpokenBar) -> some View {
        Color.clear
            .frame(width: bar.frame.width, height: bar.frame.height)
            .offset(x: bar.frame.minX, y: bar.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text.format("bars.one", String(bar.number)))
            .accessibilityAction(named: text["polkaPiece.bar.choose"]) { session.chooseBar(bar.number) }
            .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.player.apply(.place(bar.id)) }
            .modifier(PolkaDiffersBar(hiding: session.tools.hiding, bar: bar.number, text: text))
    }

    /// An edge of the place over its handle (where the page reported it): its bar read, a swipe up or down moves it a bar
    /// later or earlier, and the named actions do the same.
    private func edge(_ name: String, bar: Int, start: Bool, at spot: CGPoint?) -> some View {
        let side = spot == nil ? 0 : PolkaSize.touchMin
        return Color.clear
            .frame(width: side, height: side)
            .offset(x: (spot?.x ?? 0) - side / 2, y: (spot?.y ?? 0) - side / 2)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(text.format("bars.one", String(bar)))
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

    /// The bars drawn in the notes' view now, from the page's frames of every bar, while VoiceOver runs; none otherwise.
    @MainActor private func readBars() async {
        guard voiceOver else {
            bars = []
            return
        }
        let room = CGRect(origin: .zero, size: score.webView.bounds.size)
        bars = await session.barFrames().compactMap { bar in
            guard bar.frame.intersects(room), let number = session.player.barNumber(at: bar.tick) else { return nil }
            return SpokenBar(id: bar.tick, number: number, frame: bar.frame)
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
            // `$grips` tells a new report before it is kept: placed from what it tells.
            .onReceive(score.headSpots.$grips) { grips in place(score.inView(grips).first) }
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
    let dark: Bool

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
        let score = self.score, piece = self.piece, dark = self.dark
        DispatchQueue.main.async { [weak score] in score?.show(piece, dark: dark) }
        score.watchStylus(in: view.window)
    }
}
