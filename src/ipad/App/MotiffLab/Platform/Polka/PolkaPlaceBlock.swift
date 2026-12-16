import SwiftUI

/// The place's block on the shelf (kit rules, «Компоненты и состояния»; canvas B-62, B-63, P-07): with no place a hint;
/// a place by its name in `title-panel` and its bars in `caption`; the musician's own phrase by its name in their hand
/// (`hand-place`). A cross of 44 takes the place off; the arrows to the neighbouring phrases, 44×48 (kit rules,
/// «Расхождения холста с китом»), stand on either side when the caller gives them. VoiceOver reads the place in words
/// the caller gives («Такты 9–16, своя фраза «Возвращение»»).
struct PolkaPlaceBlock: View {
    enum Place: Equatable {
        case empty(hint: String)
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

    var body: some View {
        HStack(spacing: 0) {
            if let previous { neighbour(.prev, previous) }
            words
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
        .foregroundStyle(PolkaColor.onLedge)
    }

    private var hasPlace: Bool {
        if case .empty = place { return false }
        return true
    }

    @ViewBuilder private var words: some View {
        switch place {
        case .empty(let hint):
            Text(hint).polkaText(PolkaType.body).foregroundStyle(PolkaColor.onLedgeMuted)
                .padding(.horizontal, PolkaSpace.sm)
        case .bars(let name, let bars), .phrase(let name, let bars):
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
