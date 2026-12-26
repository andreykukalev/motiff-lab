import SwiftUI

/// The player's photo in a circle, or their initials (canvas B-97; smaller in «Ещё», AC-02, larger in the account's window,
/// AC-06); the account's icon while neither is known.
struct PolkaProfilePhoto: View {
    let photo: String?
    let name: String?
    var size = PolkaMeasure.profilePhoto

    var body: some View {
        // The sign and the letters keep the size they have to the circle of the settings.
        let share = size / PolkaMeasure.profilePhoto
        Group {
            if let image = PlayerProfile.image(photo) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                let initials = Self.initials(name)
                ZStack {
                    PolkaColor.surface3
                    if initials.isEmpty {
                        PolkaIcon(.user, size: PolkaMeasure.iconLarge * share)
                    } else {
                        // Two letters in a circle of a fixed size: no text to read, so they do not grow with the system's.
                        Text(initials).font(PolkaType.titlePanel.sized(PolkaType.titlePanel.size * share).fixedFont)
                    }
                }
                .foregroundStyle(PolkaColor.ink)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    /// The first letters of the name's first two words, «ИС»; one letter of an email; "" for no name.
    static func initials(_ name: String?) -> String {
        guard let name else { return "" }
        let words = name.contains("@") ? [Substring(name)] : name.split(separator: " ").prefix(2).map { $0 }
        return words.compactMap(\.first).map { String($0).uppercased() }.joined()
    }
}
