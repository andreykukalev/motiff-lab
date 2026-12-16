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

/// Samples side by side, in as many rows as the width needs, so both orientations show every one.
struct PolkaGalleryFlow: Layout {
    var spacing = PolkaSpace.lg

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map { $0.reduce(0) { $0 + $1.width } + spacing * CGFloat(max($0.count - 1, 0)) }.max() ?? 0
        let height = rows.map { $0.map(\.height).max() ?? 0 }.reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        var index = 0
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for size in row {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
                index += 1
            }
            y += (row.map(\.height).max() ?? 0) + spacing
        }
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [[CGSize]] {
        var rows: [[CGSize]] = [[]]
        var used: CGFloat = 0
        for size in subviews.map({ $0.sizeThatFits(.unspecified) }) {
            if !rows[rows.count - 1].isEmpty && used + spacing + size.width > width {
                rows.append([])
                used = 0
            }
            used += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append(size)
        }
        return rows
    }
}

/// An action that does nothing, under a canvas's words.
func polkaGalleryAction(_ title: String) -> PolkaAction {
    PolkaAction(title: title) {}
}
#endif
