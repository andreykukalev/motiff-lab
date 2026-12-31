import SwiftUI

/// «Запись этой пьесы» of «Взять в черновик» (canvas B-28; brief 4.10.8): whether the place of the piece's recording lies beside the draft, as its sound
/// or as the notes heard in it, and which recording where there are several. Nothing without one on this iPad.
struct PolkaDraftTakeRecording: View {
    /// What of it lies beside.
    struct Choice: Equatable {
        var on = false
        var original = ""
        var show = DraftEvent.Beside.sound

        var taken: (original: String, show: String)? { on ? (original, show.rawValue) : nil }
    }

    let recordings: [SourceLayers.Original]
    @Binding var choice: Choice
    let text: UIText

    var body: some View {
        if !recordings.isEmpty {
            PolkaPanelHeading(title: text["polkaDraft.take.recording"])
            PolkaTryCard(items: rows, id: \.self) { row in
                switch row {
                case .on:
                    PolkaToggle(title: text["polkaDraft.take.beside"], isOn: $choice.on, framed: true)
                        .padding(.horizontal, PolkaSpace.md).padding(.vertical, PolkaSpace.xs)
                case .which:
                    PolkaMenuRow(name: text["polkaDraft.take.which"], options: recordings.map { PolkaOption(value: $0.id, title: $0.shown) }, selection: $choice.original)
                        .padding(.horizontal, PolkaSpace.md)
                case .sound: view(.sound)
                case .notes: view(.notes)
                }
            }
        }
    }

    private enum Row { case on, which, sound, notes }

    private var rows: [Row] {
        guard choice.on else { return [.on] }
        return recordings.count > 1 ? [.on, .which, .sound, .notes] : [.on, .sound, .notes]
    }

    private func view(_ show: DraftEvent.Beside) -> some View {
        PolkaTryChoice(title: text["polkaDraft.take.\(show.rawValue)"], chosen: choice.show == show, reason: nil,
                       at: show == .notes ? text["polkaDraft.beside.pro"] : nil, told: text["polkaDraft.take.\(show.rawValue).line"]) { choice.show = show }
            .accessibilityIdentifier("ml-draft-take-\(show.rawValue)")
    }
}
