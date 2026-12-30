import SwiftUI

/// The signs of the labels of приёмы as VoiceOver has them (kit «Полка», «Метки приёмов»; canvas T-02; brief
/// 4.11.10; review of #1077, MUST 1). The notes' picture is hidden from VoiceOver (PolkaPieceNotes), so each labelled
/// place in view is a button of its own over its sign, where the page drew it (`LabelSignsModel.spots`), named as the
/// sign («Метка: сексты, такты 10–13»). Its touch chooses the place and opens the sign's menu at it, as a tap on the
/// sign does; its named actions are the menu's own: «Все места «…»» and «Снять метку с этого места» for each label of the
/// place, and «Перенести». Built by PolkaPieceNotes among the notes' elements; it only reads the labels and asks the session.
struct PolkaPieceLabelElements: View {
    /// A labelled place in view: its place and labels, and where its element is in the notes' view.
    struct Spoken: Identifiable, Equatable {
        let id: String
        let place: PieceLabelsAnswer.Place
        let frame: CGRect
    }

    /// What a named action of a sign's element does.
    enum Action: Equatable {
        case all(String)
        case move
        case remove(String)
    }

    /// Observed for the sound's bars, which a place is named by (`ready`).
    @ObservedObject var session: PolkaPieceSession
    let labels: PolkaPieceLabelsModel
    let signs: LabelSignsModel
    /// «Все места «…»»: the library's list of the label's places; nil where the screen has no way there.
    let all: ((String) -> Void)?
    /// The elements as they lie now, while VoiceOver runs: laid again when the labels change, when the page draws their
    /// signs anew, and when the notes scroll or zoom, which the page does not report again.
    @State private var laid: [Spoken] = []

    /// The labelled places whose sign is in the notes' `room`, each over its sign (`spots`, in the document's pixels;
    /// `inView` says where such an area is on the screen now). A place the page drew no sign for has no element.
    static func spoken(_ places: [PieceLabelsAnswer.Place], spots: [LabelSpot], room: CGRect, inView: (CGRect) -> CGRect) -> [Spoken] {
        places.compactMap { place in
            guard let frame = spots.first(where: { $0.place == place.ticks }).map({ inView($0.target) }), frame.intersects(room) else { return nil }
            return Spoken(id: "\(place.onset)-\(place.end)", place: place, frame: frame)
        }
    }

    /// The menu's actions as the element names them: «Все места «…»» for each label where the list can open
    /// (`lists`), «Перенести», then «Снять метку с этого места», by the label's name where the place has several.
    static func actions(_ names: [String], lists: Bool, _ text: UIText) -> [(title: String, action: Action)] {
        let all: [(title: String, action: Action)] = lists ? names.map { (title: PolkaLabelWords.allPlaces($0, text), action: .all($0)) } : []
        return all + [(title: text["polkaPiece.label.move"], action: .move)] + names.map { (title: PolkaLabelWords.remove($0, among: names, text), action: .remove($0)) }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(laid) { element($0) }
        }
        // `$places` and `$spots` tell a new value before it is kept: laid from what they tell.
        .onReceive(labels.$places) { lay($0.places, signs.spots) }
        .onReceive(signs.$spots) { lay(labels.places.places, $0) }
        .onReceive(session.score.webView.scrollView.publisher(for: \.contentOffset)) { _ in lay(labels.places.places, signs.spots) }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)) { _ in
            lay(labels.places.places, signs.spots)
        }
    }

    private func element(_ label: Spoken) -> some View {
        Color.clear
            .frame(width: label.frame.width, height: label.frame.height)
            .offset(x: label.frame.minX, y: label.frame.minY)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(labels.spoken(label.place))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { labels.signTapped(label.place.ticks, at: label.frame) }
            .accessibilityActions {
                ForEach(Self.actions(label.place.names, lists: all != nil, session.text), id: \.title) { item in
                    Button(item.title) { perform(item.action, at: label.place.ticks) }
                }
            }
    }

    /// The elements over the signs where the scroll and the zoom have them now. Changes `laid`, only while VoiceOver
    /// runs, so a scroll without it draws nothing more.
    private func lay(_ places: [PieceLabelsAnswer.Place], _ spots: [LabelSpot]) {
        guard PolkaPieceNotes.speaks else { return }
        let score = session.score
        let room = CGRect(origin: .zero, size: score.webView.bounds.size)
        let now = Self.spoken(places, spots: spots, room: room, inView: { score.inView($0) })
        if now != laid { laid = now }
    }

    private func perform(_ action: Action, at place: Range<Double>) {
        switch action {
        case .all(let name):
            labels.closeMenu()
            all?(name)
        case .move:
            PolkaPieceLabelMenu.move(place, in: session)
        case .remove(let name):
            labels.takeOff(name, from: place)
        }
    }
}

/// A bar's element while «Перенести» asks for a label's new place: its action puts the place there, as a tap on the bar does.
struct PolkaLabelMoveBar: ViewModifier {
    @ObservedObject var signs: LabelSignsModel
    /// Where the bar starts, in ticks.
    let bar: Double
    let text: UIText

    func body(content: Content) -> some View {
        if signs.moving == nil {
            content
        } else {
            content.accessibilityAction(named: text["polkaPiece.label.move.here"]) { signs.put(at: bar) }
        }
    }
}
