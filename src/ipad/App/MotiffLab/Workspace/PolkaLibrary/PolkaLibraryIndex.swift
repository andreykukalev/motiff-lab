import SwiftUI

/// The letters at the list's edge (brief 4.1.5, 6.8.2 item 3; canvas B-58: «Перейти к букве: кириллица, затем латиница»):
/// the alphabet of the interface's language first and the other's after it when a title starts with one of its letters,
/// thinned with dots where the strip's height does not hold every letter (`LibraryShelf.indexMarks`), so its last letter
/// never leaves the screen; a touch or a drag along it goes to the letter under the finger (the first title filed under
/// it, else the next one). The strip is one target 44 wide; VoiceOver reads it as one adjustable element that steps
/// through the letters the list holds.
struct PolkaLibraryIndex: View {
    let letters: [String]
    let language: String
    let text: UIText
    let go: (String) -> Void
    @State private var spoken: Int = 0
    /// A letter's line, growing with the system's text size as the letters do.
    @ScaledMetric(relativeTo: .body) private var line = PolkaType.small.size * PolkaType.small.lineHeight
    /// The dot that stands for the letters left out (B-58).
    private static let more = "•"

    var body: some View {
        GeometryReader { proxy in
            let marks = LibraryShelf.indexMarks(LibraryShelf.indexAlphabets(letters, language: language), lines: Int(proxy.size.height / line))
            VStack(spacing: 0) {
                ForEach(marks, id: \.letter) { mark in
                    Text(mark.drawn ? mark.letter : Self.more)
                        .polkaText(PolkaType.small)
                        .foregroundStyle(mark.drawn && letters.contains(mark.letter) ? PolkaColor.ink : PolkaColor.textMuted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: proxy.size.height / CGFloat(max(marks.count, 1)))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard !marks.isEmpty, proxy.size.height > 0 else { return }
                let at = Int(drag.location.y / proxy.size.height * CGFloat(marks.count))
                go(marks[min(max(at, 0), marks.count - 1)].letter)
            })
        }
        .frame(width: PolkaSize.touchMin)
        .padding(.vertical, PolkaSpace.sm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaLibrary.index"])
        .accessibilityValue(letters.indices.contains(spoken) ? letters[spoken] : "")
        .accessibilityAdjustableAction { direction in
            guard !letters.isEmpty else { return }
            switch direction {
            case .increment: spoken = min(spoken + 1, letters.count - 1)
            case .decrement: spoken = max(spoken - 1, 0)
            @unknown default: return
            }
            go(letters[spoken])
        }
    }
}
