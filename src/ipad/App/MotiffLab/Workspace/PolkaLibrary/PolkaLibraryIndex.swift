import SwiftUI

/// The letters at the list's edge (kit rules, «Указатель букв»; canvas L2-01, L2-04): only those with pieces under them,
/// the letters of the alphabet that is not the interface's as one line, «A–Z»; thinned with dots where the strip's height
/// does not hold every one (`LibraryShelf.indexMarks`); the letter of the piece at the list's top white on an `ink` plate.
/// A touch or a drag along it goes to the first piece under the letter under the finger. The strip is one target 44 wide;
/// VoiceOver reads it as one adjustable element, «Буква В, 18 пьес», that steps through the letters.
struct PolkaLibraryIndex: View {
    let list: PolkaLibraryList
    @ObservedObject var top: PolkaLibraryListTop
    let text: UIText
    let go: (PolkaLibraryList.IndexLetter) -> Void
    /// The letter touched or stepped to, until the list is scrolled away from it (E-polka-library-4).
    @State private var stepped: PolkaLibraryList.SteppedLetter?
    /// A letter's line, growing with the system's text size as the letters do.
    @ScaledMetric(relativeTo: .body) private var line = PolkaLibraryMeasure.indexLine
    /// The dot that stands for the letters left out.
    private static let more = "•"

    var body: some View {
        let index = list.index
        let current = stepped?.letter ?? list.indexLetter(top: top.piece)
        GeometryReader { proxy in
            let marks = LibraryShelf.indexMarks(index.map(\.letter), lines: Int(proxy.size.height / line))
            VStack(spacing: 0) {
                ForEach(marks, id: \.letter) { mark in
                    let on = mark.drawn && mark.letter == current?.letter
                    Text(mark.drawn ? mark.letter : Self.more)
                        .polkaText(PolkaType.appLabel)
                        .foregroundStyle(on ? PolkaColor.paper : PolkaColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(PolkaBar.leastScale)
                        .frame(maxWidth: .infinity)
                        .frame(height: line)
                        .background(on ? PolkaColor.ink : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
                }
            }
            .padding(.horizontal, PolkaSpace.sm)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard !marks.isEmpty else { return }
                let letter = marks[min(max(Int(drag.location.y / line), 0), marks.count - 1)].letter
                guard letter != stepped?.letter.letter, let target = index.first(where: { $0.letter == letter }) else { return }
                step(to: target)
            })
        }
        .frame(width: PolkaSize.touchMin)
        .padding(.top, PolkaLibraryMeasure.columnsHead)
        .onChange(of: top.piece) { _, piece in
            if stepped?.stays(top: piece) == false { stepped = nil }
        }
        .onChange(of: index) { _, _ in stepped = nil }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaLibrary.index"])
        .accessibilityValue(current.map { text.format("polkaLibrary.index.value", $0.letter, text.count("polkaLibrary.pieces", $0.pieces)) } ?? "")
        .accessibilityAdjustableAction { direction in
            guard !index.isEmpty else { return }
            let at = current.flatMap { now in index.firstIndex { $0.letter == now.letter } }
            switch direction {
            case .increment: step(to: index[at.map { min($0 + 1, index.count - 1) } ?? 0])
            case .decrement: step(to: index[at.map { max($0 - 1, 0) } ?? 0])
            @unknown default: return
            }
        }
    }

    private func step(to letter: PolkaLibraryList.IndexLetter) {
        stepped = PolkaLibraryList.SteppedLetter(letter, top: top.piece)
        go(letter)
    }
}
