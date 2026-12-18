import SwiftUI

/// The letters at the list's edge (brief 4.1.5, 6.8.2 item 3; kit rules, «Указатель букв»; canvas B-58, L2-01, L2-04):
/// the alphabet of the interface's language first and the other's after it when a title (or, by composer, a composer's
/// name) starts with one of its letters, thinned with dots where the strip's height does not hold every letter
/// (`LibraryShelf.indexMarks`), so its last letter never leaves the screen. A letter without pieces is `nodata`, the
/// others `ink`, the letter of the group at the list's top white on an `ink` plate. A touch or a drag along it goes to the
/// letter under the finger (the first group filed under it, else the next one). The strip is one target 44 wide;
/// VoiceOver reads it as one adjustable element, «Буква В, 18 пьес», that steps through the letters the list holds.
struct PolkaLibraryIndex: View {
    let list: PolkaLibraryList
    @ObservedObject var shown: PolkaLibraryShownGroups
    let language: String
    let text: UIText
    let go: (PolkaLibraryList.IndexLetter) -> Void
    /// The letter VoiceOver stepped to, said until the list has scrolled there and away again (E-polka-library-4).
    @State private var stepped: PolkaLibraryList.SteppedLetter?
    /// A letter's line, growing with the system's text size as the letters do.
    @ScaledMetric(relativeTo: .body) private var line = PolkaType.small.size * PolkaType.small.lineHeight
    /// The dot that stands for the letters left out (B-58).
    private static let more = "•"

    var body: some View {
        let index = list.index
        let letters = index.map(\.letter)
        let current = stepped?.letter ?? list.indexLetter(shown: shown.ids)
        GeometryReader { proxy in
            let marks = LibraryShelf.indexMarks(LibraryShelf.indexAlphabets(letters, language: language), lines: Int(proxy.size.height / line))
            VStack(spacing: 0) {
                ForEach(marks, id: \.letter) { mark in
                    let on = mark.drawn && mark.letter == current?.letter
                    Text(mark.drawn ? mark.letter : Self.more)
                        .polkaText(PolkaType.small)
                        .foregroundStyle(on ? PolkaColor.paper : mark.drawn && !letters.contains(mark.letter) ? PolkaColor.nodata : PolkaColor.ink)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: proxy.size.height / CGFloat(max(marks.count, 1)))
                        .background(on ? PolkaColor.ink : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
                }
            }
            .padding(.horizontal, PolkaSpace.sm)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard !marks.isEmpty, proxy.size.height > 0 else { return }
                let at = Int(drag.location.y / proxy.size.height * CGFloat(marks.count))
                let letter = marks[min(max(at, 0), marks.count - 1)].letter
                guard let target = LibraryShelf.target(letter, in: letters, locale: Locale(identifier: language)) else { return }
                go(index[target])
            })
        }
        .frame(width: PolkaSize.touchMin)
        .padding(.vertical, PolkaSpace.sm)
        .onChange(of: shown.ids) { _, ids in
            if stepped?.stays(shown: ids) == false { stepped = nil }
        }
        .onChange(of: index) { _, _ in stepped = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaLibrary.index"])
        .accessibilityValue(current.map { text.format("polkaLibrary.index.value", $0.letter, text.count("polkaLibrary.pieces", $0.pieces)) } ?? "")
        .accessibilityAdjustableAction { direction in
            guard !index.isEmpty else { return }
            let at = current.flatMap { now in index.firstIndex { $0.letter == now.letter } }
            let next: Int
            switch direction {
            case .increment: next = at.map { min($0 + 1, index.count - 1) } ?? 0
            case .decrement: next = at.map { max($0 - 1, 0) } ?? 0
            @unknown default: return
            }
            stepped = PolkaLibraryList.SteppedLetter(index[next], shown: shown.ids)
            go(index[next])
        }
    }
}
