import SwiftUI

/// The place's block on the shelf (kit rules, «Компоненты и состояния»; canvas B-62, B-63, P-07): with no place a hint,
/// or where the sound is in the same two lines as a place (a recording, B-118: «с 0:42», «запись, 3:18»); a place by
/// its name in `title-panel` and its bars in `caption` (a recording's segment by its times, B-145); the musician's own
/// phrase by its name in their hand (`hand-place`). A cross of 44 takes the place off; the arrows to the neighbouring phrases, 44×48 (kit rules,
/// «Расхождения холста с китом»), stand on either side when the caller gives them. VoiceOver reads the place in words
/// the caller gives («Такты 9–16, своя фраза «Возвращение»»). Given a `width` (the recording's shelf, R-01…R-06), the
/// block is that wide whatever it says, its words cut where longer and the cross at its end, so nothing beside it moves
/// as the place changes.
struct PolkaPlaceBlock: View {
    enum Place: Equatable {
        case empty(hint: String)
        /// No place: where the sound is and what it is the sound of.
        case sound(name: String, detail: String)
        case bars(name: String, bars: String)
        case phrase(name: String, bars: String)
    }

    let place: Place
    /// What VoiceOver reads for the place.
    let spoken: String
    /// «Снять выделение»: shown only while there is a place.
    let clear: PolkaAction
    var previous: PolkaAction?
    var next: PolkaAction?
    var width: CGFloat?

    var body: some View {
        HStack(spacing: 0) {
            if let previous { neighbour(.prev, previous) }
            words
                .frame(maxWidth: width == nil ? nil : .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            if hasPlace {
                Button(action: clear.perform) {
                    PolkaIcon(.x).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaPressStyle(surface: .shelf, cornerRadius: PolkaSize.touchMin / 2))
                .accessibilityLabel(clear.title)
            }
            if let next { neighbour(.next, next) }
        }
        .frame(width: width, alignment: .leading)
        .foregroundStyle(PolkaColor.onLedge)
    }

    private var hasPlace: Bool {
        switch place {
        case .empty, .sound: return false
        case .bars, .phrase: return true
        }
    }

    @ViewBuilder private var words: some View {
        switch place {
        case .empty(let hint):
            Text(hint).polkaText(PolkaType.body).foregroundStyle(PolkaColor.onLedgeMuted)
                .padding(.horizontal, PolkaSpace.sm)
        case .sound(let name, let bars), .bars(let name, let bars), .phrase(let name, let bars):
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(name)
                    .polkaText(isPhrase ? PolkaType.handPlace : PolkaType.titlePanel)
                    .lineLimit(1)
                Text(bars).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.onLedgeMuted).lineLimit(1)
            }
            .padding(.leading, PolkaSpace.sm)
        }
    }

    private var isPhrase: Bool {
        if case .phrase = place { return true }
        return false
    }

    private func neighbour(_ icon: PolkaIconName, _ action: PolkaAction) -> some View {
        Button(action: action.perform) {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall)
                .frame(width: PolkaMeasure.neighbourWidth, height: PolkaMeasure.neighbourHeight)
        }
        .buttonStyle(PolkaPressStyle(surface: .shelf))
        .accessibilityLabel(action.title)
    }
}
