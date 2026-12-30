import SwiftUI

/// The way back to the cursor at the sheet's edge (kit rules, «Вернуться к курсору»; canvas NT-09): while the cursor is out of sight a
/// small capsule with an arrow and its bar as every address is written, «21.», at the top for a cursor before what shows, at the foot for one after it. A touch brings the
/// sheet back, which follows the music again. Gone as the cursor shows. No sign where the panels are away, over the falling notes or over a PDF.
struct PolkaCursorSign: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController

    init(session: PolkaPieceSession) {
        self.session = session
        score = session.score
    }

    var body: some View {
        if let away = score.playheadAway {
            PolkaCursorSignSide(session: session, sheet: score.drawnPlaces.sheet, away: away)
        }
    }

    /// Whether a cursor `away` is before the `lines` in view.
    nonisolated static func isBefore(_ away: Double, _ lines: Range<Double>?) -> Bool {
        lines.map { away < $0.lowerBound } ?? false
    }
}

/// The sign at the edge the sheet stands from the cursor.
private struct PolkaCursorSignSide: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var sheet: SheetInView
    let away: Double

    var body: some View {
        let text = session.text
        let at = session.player.barBeats.at(away)
        let before = PolkaCursorSign.isBefore(away, sheet.shown?.lines)
        let spoken = at.map { text.format("polkaPiece.backToCursor.spoken", $0.words(text)) } ?? text["polkaPiece.backToCursor"]
        let why = session.playing ? text["polkaPiece.scrolledAway"] : ""
        Button(action: session.returnToPlay) {
            HStack(spacing: PolkaSize.cueGap) {
                PolkaIcon(before ? .up : .down, size: PolkaMapMeasure.signArrow)
                if let at { Text(BarSpan(at.bar, at.bar).text).polkaText(PolkaType.label.sized(PolkaMapMeasure.signText).bolder).monospacedDigit().lineLimit(1) }
            }
            .foregroundStyle(PolkaColor.playhead)
            .padding(.horizontal, PolkaSize.cuePaddingX)
            .frame(minHeight: PolkaSize.cueHeight)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.cueRadius))
        .background { Capsule().fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
        .overlay { Capsule().strokeBorder(PolkaColor.playhead, lineWidth: PolkaSize.cueBorder).allowsHitTesting(false) }
        .fixedSize()
        .polkaCatches(overNotes: true)
        .accessibilityLabel(spoken)
        .accessibilityHint(why)
        .accessibilityIdentifier("ml-cursor-sign")
        .help(why.isEmpty ? spoken : why)
        .padding(.vertical, PolkaMapMeasure.signGap)
        .padding(.trailing, PolkaMapMeasure.signInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: before ? .topTrailing : .bottomTrailing)
    }
}
