import SwiftUI

/// What the chosen place is to the musician's phrases (behavior.ru.md, «Панель места, фразы и имена»; canvas F-14…F-16;
/// #1430, #1431), by which «Фраза» in its panel offers to make it one, to take the phrase away, or says why neither.
/// Pure; music-core refuses a phrase over another by itself (`phrases.edit`, "make").
enum PolkaPlacePhrase: Equatable {
    /// No phrase holds any of it: made one it is phrase `number`, and with one after it (`before`) that one counts one more.
    case free(number: Int, before: Bool)
    /// It is this phrase.
    case own(PhraseUnit)
    /// It is part of this phrase.
    case inside(Int)
    /// It lies over these phrases, by their numbers from the first to the last, and is none.
    case over(ClosedRange<Int>)

    init(of place: Range<Double>, among phrases: [PhraseUnit]) {
        let touched = phrases.filter { $0.onset < place.upperBound && place.lowerBound < $0.end }
        if let own = phrases.first(where: { $0.selectableOnset == place.lowerBound && $0.selectableEnd == place.upperBound }) {
            self = .own(own)
        } else if let first = touched.first, let last = touched.last {
            let within = first.onset <= place.lowerBound && place.upperBound <= first.end
            self = within ? .inside(first.number) : .over(first.number...last.number)
        } else {
            let earlier = phrases.filter { $0.end <= place.lowerBound }.count
            self = .free(number: earlier + 1, before: earlier < phrases.count)
        }
    }

    /// Why the place cannot be a phrase: «задевает фразы 1 и 2, а дать имя можно»; nil where it can, or is one.
    func refusal(_ text: UIText) -> String? {
        switch self {
        case .free, .own: nil
        case .inside(let number): text.format("polkaPiece.notPhrase.inside", String(number))
        case .over(let numbers):
            switch numbers.count {
            case 1: text.format("polkaPiece.notPhrase.overOne", String(numbers.lowerBound))
            case 2: text.format("polkaPiece.notPhrase.overTwo", String(numbers.lowerBound), String(numbers.upperBound))
            default: text.format("polkaPiece.notPhrase.overMany", String(numbers.lowerBound), String(numbers.upperBound))
            }
        }
    }
}

/// «Фраза» in the place's panel (canvas F-14, PS-04, F-16): «Сделать фразой» over what its number will be, «Убрать фразу» of
/// one the place is, or «Фразой не станет» with the reason and no button.
struct PolkaPlacePhraseRow: View {
    let place: PolkaPlacePhrase
    let text: UIText
    let make: () -> Void
    let remove: (PhraseUnit) -> Void

    var body: some View {
        switch place {
        case let .free(number, before):
            let becomes = before
                ? text.format("polkaPiece.makePhrase.before", String(number), String(number + 1))
                : text.format("polkaPiece.makePhrase.becomes", String(number))
            row(text["polkaPiece.makePhrase.title"], becomes, button: text["polkaPiece.makePhrase"],
                spoken: text["polkaPiece.makePhrase.spoken"], id: "ml-place-make-phrase", action: make)
        case .own(let unit):
            row(text.format("polkaPiece.phrase", String(unit.number)), text["polkaPiece.phrase.byPlace"],
                button: text["polkaPiece.removePhrase"], spoken: text.format("polkaPiece.removePhrase.spoken", String(unit.number)),
                id: "ml-place-remove-phrase") { remove(unit) }
        case .inside, .over:
            let (title, why) = (text["polkaPiece.notPhrase"], place.refusal(text) ?? "")
            PolkaPlacePanelRow(sign: .icon(.phrases), title: title, detail: why) { EmptyView() }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel([title, why].joined(separator: ": "))
                .accessibilityIdentifier("ml-place-no-phrase")
        }
    }

    private func row(_ title: String, _ detail: String, button: String, spoken: String, id: String, action: @escaping () -> Void) -> some View {
        PolkaPlacePanelRow(sign: .icon(.phrases), title: title, detail: detail) {
            Button(button) {
                PolkaSpeed.untilDrawn(PolkaSpeed.tap)
                action()
            }
            .buttonStyle(.polka(.normal))
            .fixedSize()
            .accessibilityLabel(spoken)
            .accessibilityInputLabels([spoken, button])
            .accessibilityHint(detail)
            .accessibilityIdentifier(id)
        }
    }
}
