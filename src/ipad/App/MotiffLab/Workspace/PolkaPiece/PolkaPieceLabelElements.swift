import SwiftUI

/// The signs of the labels of приёмы as VoiceOver has them (kit «Полка», «Метки приёмов»; canvas T-02; brief
/// 4.11.10; review of #1077, MUST 1). The notes' picture is hidden from VoiceOver (PolkaPieceNotes), so each labelled
/// place in view is a button of its own over its sign, where the page drew it (`LabelSignsModel.spots`), named as the
/// sign («Метка: сексты, такты 10–13»). Its touch chooses the place and opens the sign's menu at it, as a tap on the
/// sign does; its named actions are the menu's own, for each label of the place: «Все места «…»» and «Снять метку с
/// этого места». Built by PolkaPieceNotes among the notes' elements; it only reads the labels and asks the session.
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
        case remove(String)
    }

    let session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    @ObservedObject var signs: LabelSignsModel
    /// «Все места «…»»: the library's list of the label's places; nil where the screen has no way there.
    let all: ((String) -> Void)?

    /// The labelled places whose sign is in the notes' `room`, each over its sign (`spots`, in the document's pixels;
    /// `inView` says where such an area is on the screen now). A place the page drew no sign for has no element.
    static func spoken(_ places: [PieceLabelsAnswer.Place], spots: [LabelSpot], room: CGRect, inView: (CGRect) -> CGRect) -> [Spoken] {
        places.compactMap { place in
            guard let frame = spots.first(where: { $0.place == place.ticks }).map({ inView($0.target) }), frame.intersects(room) else { return nil }
            return Spoken(id: "\(place.onset)-\(place.end)", place: place, frame: frame)
        }
    }

    /// The menu's actions as the element names them: «Все места «…»» for each label where the list can open
    /// (`lists`), then «Снять метку с этого места», by the label's name where the place has several.
    static func actions(_ names: [String], lists: Bool, _ text: UIText) -> [(title: String, action: Action)] {
        let all: [(title: String, action: Action)] = lists ? names.map { (title: PolkaLabelWords.allPlaces($0, text), action: .all($0)) } : []
        return all + names.map { (title: PolkaLabelWords.remove($0, among: names, text), action: .remove($0)) }
    }

    var body: some View {
        let score = session.score
        let room = CGRect(origin: .zero, size: score.webView.bounds.size)
        ForEach(Self.spoken(labels.places.places, spots: signs.spots, room: room, inView: { score.inView($0) })) { label in
            Color.clear
                .frame(width: label.frame.width, height: label.frame.height)
                .offset(x: label.frame.minX, y: label.frame.minY)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(session.labels.spoken(label.place))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { session.labels.signTapped(label.place.ticks, at: label.frame) }
                .accessibilityActions {
                    ForEach(Self.actions(label.place.names, lists: all != nil, session.text), id: \.title) { item in
                        Button(item.title) { perform(item.action, at: label.place.ticks) }
                    }
                }
        }
    }

    private func perform(_ action: Action, at place: Range<Double>) {
        switch action {
        case .all(let name):
            session.labels.closeMenu()
            all?(name)
        case .remove(let name):
            session.labels.takeOff(name, from: place)
        }
    }
}
