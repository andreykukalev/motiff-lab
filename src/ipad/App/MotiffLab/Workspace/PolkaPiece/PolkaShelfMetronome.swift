import SwiftUI

/// The metronome on the shelf of the notes and of a PDF (kit rules, «Порядок на полке»; canvas NE-06, NE-19, PS-09), after the
/// hands: a touch of its sign turns the click on and off at once, with or without a place and while the sound still loads (it clicks on
/// its own), and «^» beside it opens its settings, the metronome's panel, or closes it. The two are one plate, lit while it runs, the bar's beats as dots under the sign (NE-10). It
/// fills the place the shelf gives it, «^» a whole touch target in every form. It alone observes the metronome, so the shelf is not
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
        PolkaShelfPlate(icon: .metro, title: text["polkaPiece.metronome"], on: metronome.running, press: {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            metronome.toggle()
        }, more: PolkaAction(title: text["polkaPiece.metronome.settings"], perform: settings), moreOpen: settingsOpen, id: "ml-metronome", dots: metronome.dots)
    }
}

/// Two buttons in one white plate of the shelf: what it switches, and «^», which opens its choice, «v» while it is open. On, the plate is `on`
/// (kit rules, «Нажатие и включение»). `id` names the first; the second is `id` with "-settings".
struct PolkaShelfPlate: View {
    let icon: PolkaIconName
    let title: String
    let on: Bool
    /// Why neither can be pressed; nil when they can.
    var unavailable: String?
    let press: () -> Void
    let more: PolkaAction
    let moreOpen: Bool
    let id: String
    /// The beats under the sign; nil where nothing clicks.
    var dots: MetronomeDots?

    var body: some View {
        HStack(spacing: 0) {
            Button(action: press) {
                VStack(spacing: PolkaSpace.xxs) {
                    PolkaIcon(icon, size: PolkaMeasure.iconShelf)
                    if let dots { PolkaDotsUnderSign(dots: dots) }
                }
                    .frame(maxWidth: .infinity)
                    .frame(height: PolkaSize.reach)
            }
            .help(title)
            .accessibilityLabel(title)
            .polkaSelected(on)
            .accessibilityIdentifier(id)
            Button(action: more.perform) {
                PolkaIcon(moreOpen ? .down : .up, size: PolkaMeasure.iconMedium).foregroundStyle(unavailable == nil ? PolkaColor.textMuted : PolkaColor.nodata)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.reach)
            }
            .help(more.title)
            .accessibilityLabel(more.title)
            .polkaSelected(moreOpen)
            .accessibilityIdentifier("\(id)-settings")
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaUnavailable(unavailable)
        .polkaFace(on: on, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        .accessibilityElement(children: .contain)
    }
}
