import SwiftUI

/// «Только чтение» in a piece's top bar (kit rules, «Верхняя строка»; canvas NE-34): a later build saved the piece, so it is
/// looked at, listened to and played here, and nothing in it is changed. A touch opens the window that says why
/// (PolkaReadOnlyHost). It stands before «Закладки», its word from the same width as theirs, else its lock alone, and the pencil's
/// place stays empty; a third of the screen has no room for both, and there the lock takes the pencil's place
/// (`inPencilPlace`). On any other piece it is nothing, and the pencil's place alone.
struct PolkaReadOnlySign: View {
    let piece: OpenPiece
    let text: UIText
    /// This is the pencil's place, empty but in a third of the screen.
    var inPencilPlace = false
    @Environment(\.polkaTopBarWidth) private var width
    @Environment(\.polkaPanelsAway) private var away

    var body: some View {
        if piece.readOnly, inPencilPlace == (width < PolkaBarMeasure.composerLeast) {
            sign
        } else if inPencilPlace {
            PolkaBarPlace()
        }
    }

    private var sign: some View {
        let worded = width >= PolkaBookmarkMeasure.wordLeast
        let title = text["polkaPiece.readOnly"]
        return Button { PieceEdits.shared.readOnlyTried.send(piece.id) } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.lock, size: PolkaMeasure.iconMedium)
                if worded { Text(title).polkaText(PolkaType.label).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, worded ? PolkaSpace.md : 0)
            .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
            .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityLabel(text["polkaPiece.readOnly.spoken"])
        .accessibilityIdentifier("ml-read-only")
        .help(title)
        .anchorPreference(key: PolkaReadOnlySignKey.self, value: .bounds) { away ? nil : $0 }
    }
}

/// Where the sign stands, for its window; nil where it is not on the screen.
private struct PolkaReadOnlySignKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// The one place where a piece opened only to read says so (canvas NE-34): over the piece's screen, whichever it is, and its
/// dialogs, the window opens as the sign is touched and by itself as a change is tried (`PieceEdits.readOnlyTried`), so nothing the
/// musician does is dropped without a word. It hangs under the sign, and where the sign is not on the screen (the falling notes,
/// sight-reading, the panels away) under the top bar's end. While the library stands over the screen (`behind`) it says nothing: what is
/// tried there is the library's to answer, and no window waits here for the way back.
struct PolkaReadOnlyHost: ViewModifier {
    let piece: OpenPiece
    let behind: Bool
    /// The window is open, and whether changes made on this iPad wait for the update (`WaitingCopies`), looked up as it opens.
    @State private var waits: Bool?

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(PolkaReadOnlySignKey.self) { sign in
                if let waits {
                    GeometryReader { proxy in
                        PolkaPopoverLayer(item: window(waits: waits, at: sign), source: sign.map { proxy[$0] } ?? corner(of: proxy.size), room: proxy.size)
                    }
                }
            }
            .onReceive(PieceEdits.shared.readOnlyTried) { tried in
                guard Self.answers(tried, on: piece.id, behind: behind), waits == nil else { return }
                Typing.shared.hide()
                waits = piece.own?.id.map { WaitingCopies(records: SyncRecords.url).has($0) } ?? false
            }
            .onChange(of: piece.id) { _, _ in waits = nil }
            .onChange(of: behind) { _, _ in waits = nil }
    }

    /// Whether a change tried on the piece `tried` is this screen's to answer.
    static func answers(_ tried: Int32, on piece: Int32, behind: Bool) -> Bool {
        tried == piece && !behind
    }

    private func window(waits: Bool, at sign: Anchor<CGRect>?) -> PolkaPopoverItem {
        let close = { self.waits = nil }
        return PolkaPopoverItem(source: sign, edge: .top, close: close, content: AnyView(PolkaReadOnlyWindow(waits: waits, close: close)))
    }

    private func corner(of room: CGSize) -> CGRect {
        CGRect(x: room.width - PolkaSize.control, y: 0, width: PolkaSize.control, height: PolkaSize.topbar)
    }
}

/// What the window says: the piece is a newer build's, what can be done with it here, that nothing of the musician's is lost, and
/// how the app is updated. There is no store to lead to yet, so that is in words, and its button closes it.
struct PolkaReadOnlyWindow: View {
    let waits: Bool
    let close: () -> Void
    private let text = UIText.current
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            Text(text["polkaPiece.readOnly.title"]).polkaText(PolkaType.cardTitle).accessibilityAddTraits(.isHeader)
            Text(text["polkaPiece.readOnly.what"]).polkaText(PolkaType.body)
            Text(text[waits ? "polkaPiece.readOnly.waits" : "polkaPiece.readOnly.kept"]).polkaText(PolkaType.body)
            Text(text["polkaPiece.readOnly.update"]).polkaText(PolkaType.body)
            Button(action: close) { Text(text["polkaPiece.readOnly.close"]).frame(maxWidth: .infinity) }
                .buttonStyle(.polka(.main))
                .accessibilityIdentifier("ml-read-only-close")
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(PolkaSpace.sm)
        .frame(width: min(PolkaBarMeasure.readOnlyWindow, room ?? .infinity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-read-only-window")
        .onAppear { UIAccessibility.post(notification: .screenChanged, argument: nil) }
    }
}
