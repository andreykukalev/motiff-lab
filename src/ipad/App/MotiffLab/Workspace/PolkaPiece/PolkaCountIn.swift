import SwiftUI

/// «Отсчёт перед записью» (kit rules, «Отсчёт»; canvas B-48): a take's own switch (`CountInSwitch`), for before the notes it is the
/// metronome that counts. Where the piece's bars are not known it is dimmed and says so.
@MainActor
enum PolkaCountIn {
    /// Why nothing can be counted: a recording's bars are not worked out. Not while the notes' sound only loads.
    static func unavailable(_ reading: TempoReading?, _ text: UIText) -> String? {
        reading?.known == false ? text["polkaPiece.countIn.noBars"] : nil
    }
}

/// The card of «Записать себя»: the switch and how long the count is, two bars or one (`CountIn.bars`).
struct PolkaCountInCard: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var countIn = CountInSwitch.shared
    @ObservedObject private var metronome = Metronome.shared

    var body: some View {
        let why = PolkaCountIn.unavailable(tempo.reading, text)
        let detail = text[CountIn.bars(of: metronome.beats) == 1 ? "polkaPiece.countIn.detail.one" : "polkaPiece.countIn.detail.two"]
        PolkaCard(row: true) {
            PolkaToggle(title: text["polkaPiece.countIn"], detail: why ?? detail, isOn: $countIn.on, unavailable: why, framed: true)
        }
    }
}
