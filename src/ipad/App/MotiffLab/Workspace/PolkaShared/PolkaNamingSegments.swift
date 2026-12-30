import SwiftUI

/// «C D E | до ре ми» (canvas IN-28, B-135): how the app names notes, everywhere at once (`NoteNaming`).
struct PolkaNamingSegments: View {
    let name: String
    let text: UIText
    @ObservedObject private var settings = DeviceSettings.shared

    var body: some View {
        PolkaSegments(name: name, options: NoteNaming.allCases.map { naming in
            PolkaOption(value: naming, title: text["noteNaming.\(naming.rawValue)"], spoken: text["noteNaming.\(naming.rawValue).spoken"])
        }, selection: Binding(get: { NoteNaming(settings.values) }, set: { settings.set(NoteNaming.setting, $0.rawValue) }))
            .accessibilityIdentifier("ml-naming")
    }
}

extension NoteNaming {
    /// A note's name with its sign as a word, for VoiceOver: «D диез».
    static func said(_ name: String, _ text: UIText) -> String {
        let signs: [Character: String] = ["♯": "sharp", "♭": "flat", "𝄪": "doubleSharp", "𝄫": "doubleFlat"]
        guard let sign = name.last, let key = signs[sign] else { return name }
        return text.format("polkaPiece.lanes.\(key)", String(name.dropLast()))
    }
}
