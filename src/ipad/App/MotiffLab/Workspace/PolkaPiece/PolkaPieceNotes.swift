import SwiftUI
import WebKit

/// The notes at the width the screen leaves them (kit rules, «Без открытой панели ноты занимают всю ширину»): the score's
/// one web view (ScoreController), shown with the piece as it opens and again when the theme changes, never engraved
/// again for a mark. For VoiceOver the notes are one element, «Ноты», whose actions do what the gestures do (kit rules,
/// «Каждое движение пальцем имеет кнопку»); the place's two edges and the sound's position are elements of their own,
/// adjustable a bar at a time.
struct PolkaPieceNotes: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    let dark: Bool

    init(session: PolkaPieceSession, dark: Bool) {
        self.session = session
        selection = session.score.selectionModel
        self.dark = dark
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPieceWebView(score: session.score, piece: session.piece, dark: dark)
            .accessibilityHidden(true)
            .overlay { elements }
    }

    /// What VoiceOver reads in the notes' place, in this order: the notes, the place's start and end, the sound's start.
    private var elements: some View {
        VStack(spacing: 0) {
            Color.clear
                .contentShape(Rectangle())
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(text["polkaPiece.notes"])
                .accessibilityHint(text["polkaPiece.notes.hint"])
                .accessibilityAction(named: text["pageView.next"]) { session.turn(1) }
                .accessibilityAction(named: text["pageView.previous"]) { session.turn(-1) }
                .accessibilityAction(named: text["polkaPiece.notes.chooseBar"]) { session.chooseSoundBar() }
            if let place = selection.selection {
                edge(text["polkaPiece.start"], bar: place.firstBar, start: true)
                edge(text["polkaPiece.end"], bar: place.lastBar, start: false)
            }
            Color.clear
                .frame(height: 0)
                .accessibilityElement()
                .accessibilityLabel(text["polkaPiece.sound"])
                .accessibilityHint(text["polkaPiece.sound.hint"])
                .accessibilityAdjustableAction { direction in
                    session.moveSound(by: direction == .increment ? 1 : -1)
                }
        }
        .accessibilityElement(children: .contain)
    }

    /// An edge of the place: its bar read, a swipe up or down moves it a bar later or earlier, and the named actions
    /// do the same.
    private func edge(_ name: String, bar: Int, start: Bool) -> some View {
        Color.clear
            .frame(height: 0)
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
}

/// The score's web view in the screen: the controller's own, which outlives a turn of the iPad and a panel opened.
struct PolkaPieceWebView: UIViewRepresentable {
    let score: ScoreController
    let piece: OpenPiece
    let dark: Bool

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
