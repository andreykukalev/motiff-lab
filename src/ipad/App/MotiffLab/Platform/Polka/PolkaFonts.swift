// How a text style finds its face among those the app carries for the kit «Полка»'s four families
// (`PolkaFontFamily.faces`, generated from tools/polka/faces.json; the files in src/ipad/App/PolkaFonts, SIL Open Font
// License, registered by Config/Info.plist's UIAppFonts).

extension PolkaFontFamily {
    /// The face at `weight`, or the family's lightest one when it has none at that weight (the tests check that every
    /// text style has its own).
    func face(weight: Int) -> String {
        let faces = Self.faces[self] ?? [:]
        return faces[weight] ?? faces.sorted { $0.key < $1.key }.first?.value ?? ""
    }
}
