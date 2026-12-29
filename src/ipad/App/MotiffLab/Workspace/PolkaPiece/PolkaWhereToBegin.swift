import SwiftUI

/// The shelf's middle as a piece opens as it was left (Andrei's assignment of 29.12; canvas NT-01): two equal buttons in the room of
/// the place and its arrows, «Фраза 2, продолжить» and «С начала, такт 1». Neither plays. The place left is named as the shelf names it,
/// a cursor left with no place by its numerals, «17.2». PolkaPieceAsLeft says how long they stand.
struct PolkaWhereToBegin: View {
    let left: PolkaPieceAsLeft.Left
    /// The place left by name; nil for a cursor alone.
    let place: PlaceName?
    /// The place left as VoiceOver hears it; nil for a cursor alone.
    let placeSpoken: String?
    /// The piece's first bar, «такт 1» or «затакт».
    let first: String
    let beats: BarBeats
    let text: UIText
    let goOn: () -> Void
    let start: () -> Void

    var body: some View {
        let cursor = beats.at(left.cursor)
        let name = place?.name ?? cursor?.text ?? ""
        HStack(spacing: PolkaSpace.sm) {
            button(.play, name, own: place?.own == true, detail: text["polkaPiece.begin.goOn"],
                   spoken: text.format("polkaPiece.begin.goOn.spoken", placeSpoken ?? cursor?.words(text) ?? name), goOn)
                .accessibilityIdentifier("ml-begin-go-on")
            button(.prev, text["polkaPiece.begin.start"], detail: first, spoken: text["polkaPiece.fromStart"], start)
                .accessibilityIdentifier("ml-begin-start")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.begin"])
    }

    private func button(_ icon: PolkaIconName, _ name: String, own: Bool = false, detail: String, spoken: String,
                        _ action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        return Button(action: action) {
            HStack(spacing: PolkaShelfMeasure.beginGap) {
                PolkaIcon(icon, size: PolkaMeasure.iconLarge).foregroundStyle(PolkaColor.ink)
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    Text(name).polkaText(own ? PolkaType.handPlace : PolkaType.tempo.sized(PolkaShelfMeasure.beginName))
                        .foregroundStyle(own ? PolkaColor.pencil : PolkaColor.ink)
                    Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .lineLimit(1)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.reach)
            .contentShape(shape)
        }
        .buttonStyle(PolkaPlaceBlockStyle())
        .background(PolkaColor.paper, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) }
        .accessibilityLabel(spoken)
    }
}
