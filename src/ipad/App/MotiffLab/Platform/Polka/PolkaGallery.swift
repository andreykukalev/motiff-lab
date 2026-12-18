#if DEBUG
import SwiftUI

/// The kit «Полка»'s gallery, in Debug builds only: every component in its states, for the pictures the Screens target
/// takes (tests/ipad/MotiffLabScreens/PolkaGalleryUITests.swift). `-ml-polka-gallery` opens it in place of the app,
/// `-ml-polka-theme light` or `dark` picks the theme, else the device's. No screen of the app leads to it. Its words are
/// the canvas's where it has them; they are samples, not the app's texts.
enum PolkaGallery {
    static let requested = ProcessInfo.processInfo.arguments.contains("-ml-polka-gallery")

    static var appearance: PolkaAppearance {
        let arguments = ProcessInfo.processInfo.arguments
        guard let at = arguments.firstIndex(of: "-ml-polka-theme"), arguments.indices.contains(at + 1) else { return .system }
        return PolkaAppearance(rawValue: arguments[at + 1]) ?? .system
    }
}

enum PolkaGallerySection: String, CaseIterable {
    case buttons, shelf, choices, cards, panel, floating, type

    var title: String {
        switch self {
        case .buttons: "Кнопки"
        case .shelf: "Полка"
        case .choices: "Выбор"
        case .cards: "Карточки"
        case .panel: "Панель"
        case .floating: "Окна"
        case .type: "Текст"
        }
    }
}

struct PolkaGalleryScreen: View {
    @State private var section = PolkaGallerySection.buttons

    var body: some View {
        VStack(spacing: 0) {
            PolkaSegments(name: "Разделы галереи",
                          options: PolkaGallerySection.allCases.map { PolkaOption(value: $0, title: $0.title) },
                          selection: $section)
                .padding(PolkaSpace.lg)
                .background(PolkaColor.paper)
            ScrollView {
                page
                    .padding(PolkaSpace.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(PolkaColor.ground)
        .polkaPopoverHost()
        .preferredColorScheme(PolkaGallery.appearance.colorScheme)
    }

    @ViewBuilder private var page: some View {
        switch section {
        case .buttons: PolkaGalleryButtons()
        case .shelf: PolkaGalleryShelf()
        case .choices: PolkaGalleryChoices()
        case .cards: PolkaGalleryCards()
        case .panel: PolkaGalleryPanels()
        case .floating: PolkaGalleryFloating()
        case .type: PolkaGalleryType()
        }
    }
}

/// A sample with its name over it, on paper or on the shelf.
struct PolkaGallerySample<Content: View>: View {
    let name: String
    var surface: PolkaSurface = .paper
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(name).polkaText(PolkaType.small).foregroundStyle(surface.muted)
            content
        }
    }
}

/// An action that does nothing, under a canvas's words.
func polkaGalleryAction(_ title: String) -> PolkaAction {
    PolkaAction(title: title) {}
}
#endif
