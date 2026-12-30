import Combine
import SwiftUI

/// Whether the app may say one thing by itself about a piece opened for the first time (brief 4.7.11; canvas B-01): one
/// switch for every piece in «Ещё», on until the musician turns it off; kept on this iPad.
@MainActor
final class PolkaObservationSwitch: ObservableObject {
    static let shared = PolkaObservationSwitch()
    static let offKey = "motiff.hint.beginning.off"

    @Published var on: Bool {
        didSet { store.set(!on, forKey: Self.offKey) }
    }
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        on = !store.bool(forKey: Self.offKey)
    }
}

/// The one observation about a piece opened for the first time (#1131; brief 4.7.11; canvas B-01, B-02): that its
/// beginning seems to come back later, where music-core finds that it does (`beginning`), else nothing. «Показать» rings
/// the beginning and its returns in the notes and brings the first return into view; the × takes the words and the rings
/// away. It is the app's guess, asks nothing and sets nothing. It owns what is `shown`; the rings are the score's.
@MainActor
final class PolkaPieceObservation: ObservableObject {
    /// The observation on the screen; nil while there is none.
    @Published private(set) var shown: Fact?
    private let piece: OpenPiece
    private let score: ScoreController
    private let text: UIText
    private let allowed: PolkaObservationSwitch
    private var following: AnyCancellable?

    init(piece: OpenPiece, score: ScoreController, text: UIText, allowed: PolkaObservationSwitch = .shared) {
        self.piece = piece
        self.score = score
        self.text = text
        self.allowed = allowed
        // Turned off in «Ещё», the one on the screen goes too.
        following = allowed.$on.filter { !$0 }.sink { [weak self] _ in self?.close() }
    }

    /// The observation shown where there is one to say, once for a piece on this iPad (`ViewStates.observationKey`), and
    /// said to VoiceOver. Whether it shows. Once, as the piece opens.
    func offer(in defaults: UserDefaults = .standard) async -> Bool {
        guard allowed.on, let id = piece.own?.id, !defaults.bool(forKey: ViewStates.observationKey(id)) else { return false }
        let number = piece.id
        let answer = await MusicCore.run { PieceCore(piece: number).send(.beginning) }
        guard let fact = (facadeObject(answer)?["beginning"] as? [String: Any]).flatMap(Fact.init(answer:)), fact.places.count > 1 else { return false }
        defaults.set(true, forKey: ViewStates.observationKey(id))
        shown = fact
        UIAccessibility.post(notification: .announcement, argument: fact.text)
        return true
    }

    /// «Показать»: the beginning and each return ringed, the first return in view. Changes `ScoreController.ringed`.
    func show() {
        guard let places = shown?.places else { return }
        score.highlight(places, scroll: false)
        Task { await score.reveal(places[1].onset) }
        UIAccessibility.post(notification: .announcement, argument:
            text.format("polkaPiece.beginning.shown", places.map(\.label).joined(separator: ", ")))
    }

    /// The ×: the words go with the rings they made. Changes `ScoreController.ringed`.
    func close() {
        if marks(score.ringed) { score.highlight([], scroll: false) }
        if shown != nil { shown = nil }
    }

    /// Whether the places ringed are this observation's.
    func marks(_ ringed: [Fact.Place]) -> Bool {
        shown.map { $0.places == ringed } ?? false
    }
}

/// The observation at the end of the piece's line, where it covers no note, until its × or the piece is left. All
/// else that stands on the line comes before it (PolkaPieceLine).
struct PolkaObservationOnLine: View {
    let session: PolkaPieceSession
    @ObservedObject var observation: PolkaPieceObservation

    init(session: PolkaPieceSession) {
        self.session = session
        observation = session.offers.observation
    }

    var body: some View {
        if let shown = observation.shown {
            PolkaNotice(text: shown.text, action: PolkaAction(title: session.text["polkaPiece.beginning.show"], perform: show),
                        dismiss: PolkaAction(title: session.text["polkaPiece.beginning.close"], perform: observation.close))
                .padding(.horizontal, PolkaSpace.md)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// What stands over the notes gives way to them, where the places are ringed (E-beginning-5); the window «Падающие ноты» after them, as
    /// for an answer's place (PolkaPieceAssistant).
    private func show() {
        session.tools.acts.beside?.leave(in: session)
        session.sheet.eye.open()
        observation.show()
        session.tools.window.leave()
    }
}
