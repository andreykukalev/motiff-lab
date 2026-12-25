import SwiftUI

extension View {
    /// The room the keyboard takes, left under a panel's foot whose field is typed in: the piece's screen keeps its size
    /// under the keyboard (PolkaPieceFrame), so the foot alone rises over it and the panel's content scrolls in what is
    /// left.
    func polkaAboveKeyboard() -> some View { modifier(PolkaKeyboardRoom()) }

    /// Tells the top edge of the keyboard at the window's foot as it comes, goes or changes, nil while none is there, in the
    /// keyboard's own time.
    func onPolkaKeyboard(_ moved: @escaping (CGFloat?) -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            let seconds = note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval ?? 0
            withAnimation(.easeOut(duration: seconds)) { moved(PolkaKeyboardRoom.top(of: note)) }
        }
    }
}

/// The room left under a view for the keyboard over it. Only a keyboard that lies at the screen's foot, as wide as the
/// window or wider, takes any: a floating or split one is moved by the musician.
struct PolkaKeyboardRoom: ViewModifier {
    /// The keyboard's top edge in the window; nil while none is at its foot.
    @State private var top: CGFloat?
    /// The view's lower edge in the window, the room included: it stays while the room under it grows.
    @State private var bottom: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .padding(.bottom, Self.room(bottom: bottom, keyboard: top))
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { bottom = $0 }
            .onPolkaKeyboard { top = $0 }
    }

    static func room(bottom: CGFloat, keyboard top: CGFloat?) -> CGFloat {
        top.map { max(bottom - $0, 0) } ?? 0
    }

    /// The top edge of a keyboard with `frame` in a window of `size`; nil when it is not at the window's foot.
    static func top(of frame: CGRect, in size: CGSize) -> CGFloat? {
        frame.minX <= 0 && frame.maxX >= size.width && frame.maxY >= size.height && frame.minY < size.height ? frame.minY : nil
    }

    fileprivate static func top(of note: Notification) -> CGFloat? {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let window = UIApplication.shared.connectedScenes.lazy.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first
        else { return nil }
        return top(of: window.convert(frame, from: window.screen.coordinateSpace), in: window.bounds.size)
    }
}
