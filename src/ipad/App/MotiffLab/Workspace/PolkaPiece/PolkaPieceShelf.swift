import SwiftUI

/// The shelf (kit rules, «Области» and «Компоненты и состояния»: dark, always at the bottom, 72 high, Play 58; canvas B-62,
/// B-63, P-01): the place's block, a `ledge-3` divider and Play. In portrait it has two rows of Play's height (P-01, kit
/// rules «Платформа и экран»: nothing goes into «Ещё»); the rest of its items are the later stages', in `items` and
/// `second`. With no place its block says how to choose one, and Play plays the piece from the sound's position.
struct PolkaPieceShelf<Items: View, Second: View>: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    let landscape: Bool
    let items: Items
    let second: Second

    init(session: PolkaPieceSession, landscape: Bool, @ViewBuilder items: () -> Items, @ViewBuilder second: () -> Second) {
        self.session = session
        selection = session.score.selectionModel
        self.landscape = landscape
        self.items = items()
        self.second = second()
    }

    /// The shelf's height: one row of 72 in landscape, two of Play's height with the canvas's margins in portrait (P-01).
    static func height(landscape: Bool) -> CGFloat {
        landscape ? PolkaSize.shelf : PolkaSize.play * 2 + PolkaSpace.xxs + PolkaSpace.xs
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                place
                Rectangle().fill(PolkaColor.ledge3).frame(width: PolkaMeasure.lineWidth, height: PolkaSize.touchMin)
                    .accessibilityHidden(true)
                PolkaPlayButton(playing: session.playing, title: playTitle,
                                unavailable: session.soundFailed ? session.text["polkaPiece.soundFailed"] : nil,
                                action: session.play)
                items
                Spacer(minLength: 0)
            }
            .frame(height: landscape ? PolkaSize.shelf : PolkaSize.play)
            if !landscape {
                HStack(spacing: PolkaSpace.sm) {
                    second
                    Spacer(minLength: 0)
                }
                .frame(height: PolkaSize.play)
            }
        }
        .padding(.horizontal, PolkaSpace.md)
        .padding(.top, landscape ? 0 : PolkaSpace.xxs)
        .padding(.bottom, landscape ? 0 : PolkaSpace.xs)
        .frame(height: Self.height(landscape: landscape))
        .background(PolkaColor.ledge.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
    }

    private var place: some View {
        let text = session.text
        guard let chosen = selection.selection else {
            return PolkaPlaceBlock(place: .empty(hint: text["polkaPiece.placeHint"]), spoken: text["polkaPiece.placeHint"],
                                   clear: PolkaAction(title: text["polkaPiece.clear"]) {})
        }
        let bars = session.bars(chosen.firstBar, chosen.lastBar)
        let name = text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1)
        return PolkaPlaceBlock(place: .bars(name: name, bars: bars), spoken: text.format("polkaPiece.place.spoken", bars),
                               clear: PolkaAction(title: text["polkaPiece.clear"]) { session.score.clearSelection() })
    }

    private var playTitle: String {
        if session.playing { return session.text["polkaPiece.pause"] }
        return session.text[selection.selection == nil ? "polkaPiece.listenPiece" : "polkaPiece.listenPlace"]
    }
}

extension PolkaPieceShelf where Items == EmptyView, Second == EmptyView {
    /// The shelf of stage 1's frame: the place and Play.
    init(session: PolkaPieceSession, landscape: Bool) {
        self.init(session: session, landscape: landscape, items: { EmptyView() }, second: { EmptyView() })
    }
}
