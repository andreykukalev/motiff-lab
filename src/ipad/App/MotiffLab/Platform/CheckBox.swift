import SwiftUI

/// A tick box (ds.css `.check`): the accent with the on-accent tick while on, a strong hairline square while off. The one
/// tick box of the app: the library's choosing, the folder import's lists, «Добавить пьесы» and a piece's playlists in
/// its properties.
struct CheckBox: View {
    let on: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: CGFloat.ds("r-xs"))
                .fill(on ? Color.ds("accent") : Color.ds("surface-2"))
            RoundedRectangle(cornerRadius: CGFloat.ds("r-xs"))
                .strokeBorder(on ? Color.ds("accent") : Color.ds("hairline-strong"), lineWidth: 1.5)
            if on { Icon(name: "check", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("on-accent")) }
        }
        .frame(width: CGFloat.ds("icon-m"), height: CGFloat.ds("icon-m"))
        .accessibilityHidden(true)
    }
}
