import SwiftUI

/// The letters at the list's edge (brief 4.1.5, 6.8.2 item 3; canvas B-58: «Перейти к букве: кириллица, затем латиница»):
/// the alphabet of the interface's language first and the other's after it when a title starts with one of its letters;
/// a touch or a drag along it goes to the letter under the finger (the first title filed under it, else the next one).
/// The strip is one target 44 wide; VoiceOver reads it as one adjustable element that steps through the letters the list
/// holds.
struct PolkaLibraryIndex: View {
    let letters: [String]
    let language: String
    let text: UIText
    let go: (String) -> Void
    @State private var spoken: Int = 0

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                ForEach(shown, id: \.self) { letter in
                    Text(letter)
                        .polkaText(PolkaType.small)
                        .foregroundStyle(letters.contains(letter) ? PolkaColor.ink : PolkaColor.textMuted)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let shown = shown
                guard !shown.isEmpty, proxy.size.height > 0 else { return }
                let at = Int(drag.location.y / proxy.size.height * CGFloat(shown.count))
                go(shown[min(max(at, 0), shown.count - 1)])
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

    /// The interface language's alphabet first (Russian: Cyrillic, then Latin), the other only when a title needs it.
    private var shown: [String] {
        let cyrillic = letters.contains { LibraryShelf.cyrillic.contains($0) }
        let latin = letters.contains { LibraryShelf.latin.contains($0) }
        if language == "ru" { return LibraryShelf.cyrillic + (latin ? LibraryShelf.latin : []) }
        return LibraryShelf.latin + (cyrillic ? LibraryShelf.cyrillic : [])
    }
}
