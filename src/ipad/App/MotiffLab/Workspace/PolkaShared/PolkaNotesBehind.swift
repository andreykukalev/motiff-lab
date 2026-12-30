import SwiftUI

/// The notes as they stood when a window opened over them, seen under it while it is pulled down (kit rules, «Панель окном
/// во всю ширину»: «ноты под окном без затемнения»; IN-49): a picture of their view, for the view itself is in the window
/// now. Turned since, or never taken, clean paper stands there.
struct PolkaNotesBehind: View {
    let picture: UIView?

    var body: some View {
        GeometryReader { room in
            PolkaColor.paper
            if let picture, picture.frame.width == room.size.width {
                PolkaPicture(picture: picture).frame(width: picture.frame.width, height: picture.frame.height)
                    .padding(.top, PolkaSize.topbar)
            }
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// A picture of a view that UIKit took (`snapshotView`), in SwiftUI.
struct PolkaPicture: UIViewRepresentable {
    let picture: UIView

    func makeUIView(context: Context) -> UIView { picture }

    func updateUIView(_ view: UIView, context: Context) {}
}

/// The piece screen's top bar and content as a window over the notes, where they are one (`behind`; PolkaWindow).
struct PolkaWindowOverNotes: ViewModifier {
    let behind: PolkaNotesBehind?
    let seen: Bool
    let on: GeometryProxy

    func body(content: Content) -> some View {
        let safe = on.safeAreaInsets
        content.polkaWholeWindow(behind != nil, seen: behind != nil && seen, top: safe.top, screen: safe.top + on.size.height + safe.bottom) { behind }
    }
}
