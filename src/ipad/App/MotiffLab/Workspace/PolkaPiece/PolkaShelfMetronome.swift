import SwiftUI

/// The metronome on the shelf of the notes and of a PDF (kit rules, «Порядок на полке»; canvas NE-06, NE-19, PS-09), after the
/// hands: a touch of its sign turns the click on and off at once, with or without a place and while the sound still loads (it clicks on
/// its own), and «^» beside it opens its settings, the metronome's panel, or closes it. The two are one plate, lit while it runs. It
/// fills the place the shelf gives it (`shelf-metronome`), «^» a whole touch target in every form. It alone observes the metronome, so the shelf is not
/// drawn again when it changes.
struct PolkaShelfMetronome: View {
    let text: UIText
    /// Whether the settings are open, and what a press of «^» does with them.
    let settingsOpen: Bool
    let settings: () -> Void
    @ObservedObject private var metronome = Metronome.shared

    init(text: UIText, settingsOpen: Bool, settings: @escaping () -> Void) {
        self.text = text
        self.settingsOpen = settingsOpen
        self.settings = settings
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        HStack(spacing: 0) {
            Button {
                PolkaSpeed.untilDrawn(PolkaSpeed.tap)
                metronome.toggle()
            } label: {
                PolkaIcon(.metro, size: PolkaMeasure.iconShelf).foregroundStyle(PolkaColor.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: PolkaSize.reach)
            }
            .help(text["polkaPiece.metronome"])
            .accessibilityLabel(text["polkaPiece.metronome"])
            .polkaSelected(metronome.running)
            .accessibilityIdentifier("ml-metronome")
            Button(action: settings) {
                PolkaIcon(settingsOpen ? .down : .up, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.textMuted)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.reach)
            }
            .help(text["polkaPiece.metronome.settings"])
            .accessibilityLabel(text["polkaPiece.metronome.settings"])
            .polkaSelected(settingsOpen)
            .accessibilityIdentifier("ml-metronome-settings")
        }
        .buttonStyle(PolkaPlateStyle(chosen: false, cornerRadius: PolkaRadius.xl))
        .background(metronome.running ? PolkaColor.band : PolkaColor.surface2, in: shape)
        .overlay { if metronome.running { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) } }
        .accessibilityElement(children: .contain)
    }
}
