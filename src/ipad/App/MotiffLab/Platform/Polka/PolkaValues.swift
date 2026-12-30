import SwiftUI
import UIKit

// The types the kit «Полка»'s generated tokens (PolkaTokens.swift) are made of, and how SwiftUI gets a colour, a text
// style and a shadow from them. No value of the kit is written here: every one is a token there, by name.

/// A colour as the kit writes it: #RRGGBB, with its opacity where the kit gives rgba().
struct PolkaRGBA: Equatable, Sendable {
    let hex: UInt32
    let alpha: Double

    init(_ hex: UInt32, alpha: Double = 1) {
        self.hex = hex
        self.alpha = alpha
    }

    var red: Double { Double((hex >> 16) & 0xFF) / 255 }
    var green: Double { Double((hex >> 8) & 0xFF) / 255 }
    var blue: Double { Double(hex & 0xFF) / 255 }

    var uiColor: UIColor {
        UIColor(red: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(alpha))
    }
}

/// One colour of the kit in both themes. Where the kit gives no dark value the light one stands in the dark theme too
/// (kit rules, «Тёмная тема»: «токены без пары в тёмной теме берутся из светлой»).
struct PolkaColorPair: Equatable, Sendable {
    let light: PolkaRGBA
    let dark: PolkaRGBA

    init(light: PolkaRGBA, dark: PolkaRGBA? = nil) {
        self.light = light
        self.dark = dark ?? light
    }

    func value(in style: UIUserInterfaceStyle) -> PolkaRGBA {
        style == .dark ? dark : light
    }
}

extension UIColor {
    /// The pair as one colour the system resolves for the theme it draws in, the device's or the musician's choice
    /// (`PolkaAppearance`): for a UIKit control (`PolkaSwitch`) as for SwiftUI.
    static func polka(_ pair: PolkaColorPair) -> UIColor {
        let light = pair.light.uiColor
        let dark = pair.dark.uiColor
        return UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

extension Color {
    /// The pair as one colour the system resolves for the theme it draws in. Made once per token (`PolkaColor`'s static
    /// lets), so a view's body builds no colour.
    init(polka pair: PolkaColorPair) {
        self.init(uiColor: .polka(pair))
    }

    /// A colour the same in both themes: the fill's, and the dark theme's own (`dark.focus`).
    init(polka value: PolkaRGBA) {
        self.init(uiColor: value.uiColor)
    }
}

/// A text style (`typography`): its family and weight, its size in points at the default text size, its line height as
/// a multiple of the size, its tracking in ems and whether it is set in capitals.
struct PolkaTextStyle: Equatable, Sendable {
    let family: PolkaFontFamily
    let weight: Int
    let size: CGFloat
    let lineHeight: CGFloat
    let trackingEm: CGFloat
    let uppercase: Bool

    /// The face, scaled with the system's text size as Body is: kit rules, «Шрифты и текст»: «body привязан к стилю
    /// Body, остальные пропорционально».
    var font: Font {
        Font.custom(family.face(weight: weight), size: size, relativeTo: .body)
    }

    /// The same style in the weight of a label, for a fact's name among words.
    var strong: PolkaTextStyle {
        PolkaTextStyle(family: family, weight: 600, size: size, lineHeight: lineHeight, trackingEm: trackingEm, uppercase: uppercase)
    }

    /// The same style in the middle weight: a field's name, a segment not chosen.
    var medium: PolkaTextStyle {
        PolkaTextStyle(family: family, weight: 500, size: size, lineHeight: lineHeight, trackingEm: trackingEm, uppercase: uppercase)
    }

    /// The same style in the weight of plain words: a segment that cannot be chosen yet.
    var regular: PolkaTextStyle {
        PolkaTextStyle(family: family, weight: 400, size: size, lineHeight: lineHeight, trackingEm: trackingEm, uppercase: uppercase)
    }

    /// The same size and leading in the music face, for a note's sign among words («♩ = 72», «𝅗𝅥 = 36»).
    var music: PolkaTextStyle {
        PolkaTextStyle(family: .music, weight: weight, size: size, lineHeight: lineHeight, trackingEm: trackingEm, uppercase: false)
    }

    /// The same style at a size the kit's rules give and its styles lack (a phrase's number in the whole-piece strip).
    func sized(_ size: CGFloat) -> PolkaTextStyle {
        PolkaTextStyle(family: family, weight: weight, size: size, lineHeight: lineHeight, trackingEm: trackingEm, uppercase: uppercase)
    }

    /// The face at its size whatever the system's text size: for a mark drawn on a map of a fixed height (the strip's
    /// numbers), which is no text to read and has its words for VoiceOver.
    var fixedFont: Font {
        Font.custom(family.face(weight: weight), fixedSize: size)
    }

    /// The same style at the next weight up that its family carries, 600 → 700, or itself at the heaviest: a preset
    /// chosen (`typography.preset`: «выбранное 700»).
    var bolder: PolkaTextStyle {
        let heavier = (PolkaFontFamily.faces[family] ?? [:]).keys.filter { $0 > weight }.min() ?? weight
        return PolkaTextStyle(family: family, weight: heavier, size: size, lineHeight: lineHeight, trackingEm: trackingEm,
                              uppercase: uppercase)
    }
}

extension View {
    /// Text in one of the kit's styles: its face, the leading its line height adds, its tracking and its case.
    func polkaText(_ style: PolkaTextStyle) -> some View {
        font(style.font)
            .lineSpacing(style.size * max(style.lineHeight - 1, 0))
            .tracking(style.size * style.trackingEm)
            .textCase(style.uppercase ? .uppercase : nil)
    }

    /// One of the kit's two shadows (`shadow`). A CSS blur is twice the deviation SwiftUI's radius takes.
    func polkaShadow(_ shadow: PolkaShadowToken) -> some View {
        self.shadow(color: Color(polka: shadow.colour), radius: shadow.blur / 2, x: shadow.x, y: shadow.y)
    }
}

/// A shadow (`shadow`) as the kit writes it, in CSS's terms.
struct PolkaShadowToken: Equatable, Sendable {
    let x: CGFloat
    let y: CGFloat
    let blur: CGFloat
    let spread: CGFloat
    let colour: PolkaRGBA

    /// The same thrown up, under a window that comes from the screen's foot.
    var upward: PolkaShadowToken { PolkaShadowToken(x: x, y: -y, blur: blur, spread: spread, colour: colour) }
}
