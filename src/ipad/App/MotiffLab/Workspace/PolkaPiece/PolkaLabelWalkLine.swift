import SwiftUI

/// A label's walk on the piece's line (kit rules, «Метки приёмов», «Идти по метке»; canvas T-04), while its place is the
/// screen's: the label by hand with the place's bars, «К списку», «Вернуть прежнее» while there is a place to bring back, and
/// «Следующее место с меткой» with where it is, another piece's title before its bars; none after the label's last place, and no
/// «N из M». In a narrow window the ways on stand under the words.
struct PolkaLabelWalkLine: View {
    let session: PolkaPieceSession
    @ObservedObject var labels: PolkaPieceLabelsModel
    let walk: PolkaLabelWalk
    let links: PolkaLabelLinks

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                words
                ways
            }
            VStack(alignment: .leading, spacing: 0) {
                words
                HStack(spacing: PolkaSpace.sm) { ways }.padding(.bottom, PolkaSpace.sm)
            }
        }
        .padding(.leading, PolkaSpace.md)
        .padding(.trailing, PolkaSpace.xs)
        .frame(minHeight: PolkaSize.control)
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.md).strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
        .polkaCatches()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-label-walk")
    }

    private var text: UIText { session.text }

    private var words: some View {
        let place = session.score.selectionModel.selection.map(session.address(of:))
        return HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(walk.label).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
            if let place { Text(place.text).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit() }
        }
        .lineLimit(1)
        .padding(.vertical, PolkaSpace.sm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([walk.label, place?.words(text)].compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder private var ways: some View {
        way(text["polkaPiece.label.toList"], spoken: text.format("polkaPiece.label.toList.spoken", walk.label)) { links.list(walk.label) }
        if labels.walkBringsBack { way(text["polkaPiece.label.bringBack"], perform: labels.bringBackFromWalk) }
        if let next = labels.next {
            // Another piece's beats are not read here: its place goes by its bars.
            let address = next.bars.map { next.otherPiece == nil ? session.player.barBeats.address(of: next.place.ticks, bars: $0) : BarSpan(bars: $0) }
            let title = text["polkaPiece.label.next"]
            way(([title, next.otherPiece, address?.text].compactMap { $0 }).joined(separator: " · "),
                spoken: [title, next.otherPiece, address?.words(text)].compactMap { $0 }.joined(separator: ", ")) { labels.walkOn(open: links.open) }
        }
    }

    private func way(_ title: String, spoken: String? = nil, perform: @escaping () -> Void) -> some View {
        Button(title, action: perform).buttonStyle(PolkaNoticeActionStyle())
            .accessibilityLabel(spoken ?? title)
    }
}
