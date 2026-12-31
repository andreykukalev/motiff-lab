import SwiftUI

/// The piece's pages as the stack is read at sight in a row (instruction of 30 December, part 11; canvas SP-05): a turn past their ends
/// is the stack's (PolkaSightInTurn), and a piece that comes in its turn is seen from its first page, or its last on the way back:
/// clean paper is over its pages until they stand there, never the place the piece was left at (E-inturn-3).
@MainActor
protocol PolkaPagesAtSight {
    var piece: OpenPiece { get }
    /// `past` is told of every turn beyond the ends.
    func tellsPast(_ past: @escaping (_ by: Int) -> Void)
    /// Returns once the pages are drawn and nothing moves them any more, or could not be.
    func comeToRest() async
    /// The sound off, a take kept, the pencil away, the hidden notes shown and the chosen size back.
    func startSightReading()
    /// The first screen of the first page, or the last of the last; returns once `said` is about it.
    func showEnd(last: Bool) async
    /// The pages in view in words.
    var said: String { get }
}

extension PolkaPieceSession: PolkaPagesAtSight {
    func tellsPast(_ past: @escaping (_ by: Int) -> Void) { score.tellsPast(past) }
    func comeToRest() async {
        guard await score.whenRendered() else { return }
        // As long as it takes: the sound is loaded first, and the way back moves the pages.
        while !Task.isCancelled, !offers.asLeft.isBack { try? await Task.sleep(for: PositionReport.toldWithin) }
        _ = await settled { score.renders.idle }
    }
    func showEnd(last: Bool) async {
        await score.showEnd(last: last)
        _ = await settled { last ? score.pages.atEnd : score.pages.first == 1 }
    }
    var said: String { sightReadingPages }
}

extension PolkaPdfSession: PolkaPagesAtSight {
    func tellsPast(_ past: @escaping (_ by: Int) -> Void) { pdf.pageTurns.past = past }
    func comeToRest() async {
        await appeared()
        _ = await settled { pdf.document == nil || pdf.turnsPages }
    }
    func showEnd(last: Bool) async {
        pdf.showEnd(last: last)
        _ = await settled { pdf.document == nil || (last ? pdf.atEnd : pdf.page == 1) }
    }
    var said: String { PolkaPdfShelf.spoken(pdf, text) }
}

/// What the cover of sight-reading does as it comes over a piece's `pages`: `stands` once they may be seen.
struct PolkaSightArrival: ViewModifier {
    let pages: any PolkaPagesAtSight
    @Binding var stands: Bool
    @Environment(\.polkaSightInTurn) private var inTurn

    func body(content: Content) -> some View {
        content.task {
            guard let inTurn else { return stands = true }
            pages.tellsPast { [weak inTurn] in inTurn?.go($0) }
            if await pages.comes(inTurn) {
                UIAccessibility.post(notification: .announcement, argument: PolkaSessionNotice.sentences(pages.piece.title, pages.said))
            }
            stands = true
        }
    }
}

extension PolkaPagesAtSight {
    /// The piece that comes in its turn brought to the end it is read from; false for one opened any other way, and once another piece took the
    /// screen or the mode was left meanwhile. Changes what `startSightReading` does and `inTurn`'s piece on its way.
    func comes(_ inTurn: PolkaSightInTurn) async -> Bool {
        guard let end = inTurn.end(of: piece) else { return false }
        await comeToRest()
        guard !Task.isCancelled, inTurn.end(of: piece) != nil else { return false }
        startSightReading()
        await showEnd(last: end == .last)
        defer { inTurn.stands(piece) }
        return inTurn.end(of: piece) != nil
    }
}

/// A piece of the stack that comes in its turn with a recording, other notes or two places side by side over its pages: they give way to those.
struct PolkaSightUncovers: ViewModifier {
    let materials: PolkaPieceMaterials
    var beside: () -> Void = {}
    @ObservedObject private var pageViews = PageViewModel.shared
    @Environment(\.polkaSightInTurn) private var inTurn
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content.onChange(of: pageViews.concert && enabled, initial: true) { _, on in
            guard on, inTurn?.end(of: materials.piece) != nil else { return }
            beside()
            materials.showPages()
        }
    }
}

/// The words at the foot of sight-reading: the `pages` in view, and at the piece's end what the next turn opens (canvas SP-05). Their line is
/// as high on every page where the stack goes on, so the last one is not laid out again for them.
struct PolkaSightFoot: View {
    let text: UIText
    let pages: Text
    let atEnd: Bool
    @Environment(\.polkaSightInTurn) private var inTurn

    /// «дальше Полонез», at the end of a piece the stack goes on from; nil anywhere else.
    static func next(_ inTurn: PolkaSightInTurn?, atEnd: Bool) -> String? { atEnd ? inTurn?.next?.title : nil }

    var body: some View {
        let name = PolkaType.titlePage.sized(PolkaStackMeasure.next)
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.xs) {
            pages
            if let next = Self.next(inTurn, atEnd: atEnd) {
                Text("· " + text["polkaPiece.sightReading.next"])
                Text(next).polkaText(name).foregroundStyle(PolkaColor.ink).truncationMode(.tail)
            } else if inTurn?.next != nil {
                Text(verbatim: " ").polkaText(name)
            }
        }
        .lineLimit(1)
        .foregroundStyle(PolkaColor.textMuted)
    }
}
