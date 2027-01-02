import SwiftUI

/// A bar's chord of an accompaniment (canvas B-52): the window stands at the sign the page drew, over the sheet and as large as it.
struct PolkaTryChord: View {
    @ObservedObject var offers: PolkaDraftOffers
    let text: UIText

    var body: some View {
        let button = offers.chord?.button ?? .zero
        Color.clear
            .frame(width: button.width, height: button.height)
            .polkaPopover(isPresented: Binding { offers.chord != nil } set: { if !$0 { offers.chord = nil } }) {
                if let touched = offers.touched, let qualities = offers.patterns?.qualities {
                    PolkaChordChoice(chord: touched.chord, bar: touched.bar, qualities: qualities, text: text) { offers.set($0, quality: $1) }
                }
            }
            .offset(x: button.minX, y: button.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task(id: offers.chord) { if offers.chord != nil { await offers.read() } }
    }
}

/// The root, its sign and the kind of chord, put together; or no chord, so that the bar is silent. The piece's own chords stay.
private struct PolkaChordChoice: View {
    let bar: Int
    let qualities: [DraftAccompanimentsAnswer.Quality]
    let text: UIText
    /// The root, nil for silence, and the kind.
    let put: ((step: Int, alter: Int)?, String) -> Void
    @State private var step: Int
    @State private var alter: Int
    @State private var quality: String
    private let silent: Bool

    /// The roots as chord symbols write them, from C.
    private static let roots = ["C", "D", "E", "F", "G", "A", "B"]
    private static let signs: [(alter: Int, sign: String)] = [(0, ""), (1, "♯"), (-1, "♭")]

    init(chord: DraftLanesAnswer.Accompaniment.Chord, bar: Int, qualities: [DraftAccompanimentsAnswer.Quality], text: UIText,
         put: @escaping ((step: Int, alter: Int)?, String) -> Void) {
        self.bar = bar
        self.qualities = qualities
        self.text = text
        self.put = put
        silent = chord.state != "chord"
        _step = State(initialValue: chord.step ?? 0)
        _alter = State(initialValue: chord.alter ?? 0)
        _quality = State(initialValue: chord.quality ?? qualities.first?.quality ?? "")
    }

    /// «Am», «E♭7».
    private var symbol: String {
        Self.roots[step] + (Self.signs.first { $0.alter == alter }?.sign ?? "") + (qualities.first { $0.quality == quality }?.suffix ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(text.format("polkaDraft.chord.title", BarSpan(bar, bar).text)).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityLabel(text.format("polkaDraft.chord.title", BarSpan(bar, bar).words(text))).accessibilityAddTraits(.isHeader)
            PolkaFieldColumns {
                PolkaListField(label: text["polkaDraft.chord.root"], options: Self.roots.enumerated().map { PolkaOption(value: $0, title: $1) }, selection: $step)
                PolkaListField(label: text["polkaDraft.chord.sign"], options: Self.signs.map { PolkaOption(value: $0.alter, title: $0.sign.isEmpty ? text["polkaDraft.chord.sign.none"] : $0.sign) },
                               selection: $alter)
            }
            PolkaListField(label: text["polkaDraft.chord.kind"], options: qualities.map { PolkaOption(value: $0.quality, title: $0.title) }, selection: $quality)
            Text(text["polkaDraft.chord.line"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) { buttons }
                VStack(spacing: PolkaSpace.sm) { buttons }
            }
        }
        .padding(PolkaSpace.sm)
        .frame(width: PolkaToolMeasure.tryChord)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-try-chord")
    }

    @ViewBuilder private var buttons: some View {
        Button { put(nil, quality) } label: {
            Label { Text(text["polkaDraft.chord.silence"]).fixedSize() } icon: { PolkaIcon(.x, size: PolkaMeasure.iconSmall) }.frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.normal, place: .panel))
        .disabled(silent)
        Button { put((step, alter), quality) } label: {
            Label { Text(text.format("polkaDraft.chord.put", symbol)).fixedSize() } icon: { PolkaIcon(.check, size: PolkaMeasure.iconSmall) }.frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(.main, place: .panel))
    }
}
