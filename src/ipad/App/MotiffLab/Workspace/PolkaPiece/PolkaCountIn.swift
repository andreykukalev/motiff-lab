import SwiftUI

/// «Отсчёт» (brief 4.4.16), one switch for every piece (`CountInSwitch`) seen in three places: a row of the place's
/// panel (PS-04), and a card of the metronome's panel (B-44) and of «Записать себя» (B-48, O-03). Where the piece's bars
/// are not known it is dimmed and says so.
@MainActor
enum PolkaCountIn {
    /// Why nothing can be counted: a recording's bars are not worked out. Not while the notes' sound only loads.
    static func unavailable(_ reading: TempoReading?, _ text: UIText) -> String? {
        reading?.known == false ? text["polkaPiece.countIn.noBars"] : nil
    }
}

/// The place panel's row: three beats, the first larger, its name over what it does, and the switch.
struct PolkaCountInRow: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var countIn = CountInSwitch.shared

    var body: some View {
        let why = PolkaCountIn.unavailable(tempo.reading, text)
        let title = text["polkaPiece.countIn"]
        let detail = why ?? text["polkaPiece.countIn.detail"]
        PolkaPlacePanelRow(sign: .canvas(.countIn), title: title, detail: detail, enabled: why == nil) {
            PolkaSwitch(isOn: $countIn.on, name: title, hint: detail)
                .fixedSize()
                .polkaSwitchFrame()
                .disabled(why != nil)
        }
    }
}

/// The card of the two panels.
struct PolkaCountInCard: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var countIn = CountInSwitch.shared

    var body: some View {
        let why = PolkaCountIn.unavailable(tempo.reading, text)
        PolkaCard(row: true) {
            PolkaToggle(title: text["polkaPiece.countIn"], detail: why ?? text["polkaPiece.countIn.cardDetail"], isOn: $countIn.on,
                        unavailable: why, framed: true)
        }
    }
}
