import XCTest

@testable import MotiffLab

/// What 1.6 added at the top of Insights (docs/ux-baseline.md INS-01 and PHR-08; the UX concept's Insights stream and the
/// lead's decision 38 of the plan of 1.6, v1.6 i-18, #318): the strip «Идеи» of the ideas kept on the passage, each on the phrase
/// of its anchor, read again when the anchors change with the sheet closed, as the screen's reaction on the phrases'
/// anchors does (`WorkspaceSession` runs it as the view does); and the words of the line «Границы фраз изменились» with
/// «Привязать заново». Taken through the score's workspace over the real music-core and the kit's piece opened in Russian.
/// What the stream draws, and an anchor that matches no phrase, are the device's.
@MainActor
final class InsightsBaselineTests: XCTestCase {
    private var opened: [Int32] = []
    private let russian = UIText(language: "ru")

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// An idea kept on `unit` as «Оставить» keeps one, which music-core attaches to the phrase's anchor: the id of the one
    /// its answer adds to `kept`.
    private func keep(on unit: PhraseUnit, of piece: Int32, besides kept: [String]) async throws -> String {
        let span = #"{"span": {"onset": \#(Int(unit.onset)), "end": \#(Int(unit.end))}}"#
        let answer = await MusicCore.run {
            _ = MusicCore.call(piece: piece, "select", span)
            return MusicCore.call(piece: piece, "idea.keep", #"{"name": "Мотив", "note": "здесь", "now": "2026-11-27T12:00:00Z"}"#)
        }
        let ideas = FacadeAnswer.decode(IdeasAnswer.self, answer, of: "idea.keep")?.ideas ?? []
        return try XCTUnwrap(ideas.first { !kept.contains($0.id) && $0.anchor != nil }?.id, answer)
    }
}
