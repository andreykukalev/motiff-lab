import SwiftUI

/// One of the kit's icons (design/polka/icons, PolkaIcons.xcassets): a template that takes the colour of its text, at
/// one of the kit's sizes (18, 20, 22 or 26; 26 on the shelf). It says nothing to VoiceOver: its control names the
/// action.
struct PolkaIcon: View {
    let name: PolkaIconName
    let size: CGFloat

    init(_ name: PolkaIconName, size: CGFloat = PolkaMeasure.iconMedium) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image(name.assetName)
            .renderingMode(.template)
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// One of the signs the canvas draws that the kit's icons lack (tools/polka/canvas-signs.json, PolkaIcons.xcassets): a
/// template that takes the colour of its text, at the size its place gives. It says nothing to VoiceOver: its row or
/// control names what it is.
struct PolkaSign: View {
    let name: PolkaSignName
    let size: CGSize

    init(_ name: PolkaSignName, size: CGSize) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image(name.assetName)
            .renderingMode(.template)
            .resizable()
            .frame(width: size.width, height: size.height)
            .accessibilityHidden(true)
    }
}
