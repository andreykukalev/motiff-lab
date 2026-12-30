import SwiftUI

// The three tones of a window (instruction of 29 December, part 4; behavior.ru.md, part 8; canvas B-119): the window, the plate
// under what is only read, and white for what is pressed. No frame stands in a frame: rows inside the white are divided by a
// `line`. What a field looks like is PolkaFields.swift's.

private struct PolkaWindowTonesKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The control stands in a window, the settings or the library, not beside the notes, where it is looked at from an arm's
    /// length and keeps its `ink` outline.
    var polkaWindowTones: Bool {
        get { self[PolkaWindowTonesKey.self] }
        set { self[PolkaWindowTonesKey.self] = newValue }
    }
}

extension View {
    /// Its controls are drawn in the tones of a window (`PolkaDialogCard` gives them to every window).
    func polkaWindowTones() -> some View {
        environment(\.polkaWindowTones, true)
    }

    /// What is only read, on the window's plate: an explanation, a file, a list of what is sent, a state.
    func polkaPlate() -> some View {
        padding(.horizontal, PolkaFormMeasure.inset)
            .padding(.vertical, PolkaSpace.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PolkaColor.track, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
    }

    /// Rows that are pressed, together on the window's white; the caller divides them by `PolkaRule`.
    func polkaRaised(cornerRadius: CGFloat = PolkaRadius.md) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        return clipShape(shape)
            .background { shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.field) }
    }
}
