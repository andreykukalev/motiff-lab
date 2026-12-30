import UIKit

/// What a double tap or a squeeze of the Apple Pencil does (#479 item 8): what the player chose for it in the iPad's
/// Settings › Apple Pencil. Switching to the eraser or to the tool before is done as asked; every palette the iPad offers
/// there (the contextual palette, the colours, the ink's attributes) is the app's own, since the iPad's hold PencilKit's
/// tools and not the app's inks. Off and a system shortcut leave the app alone.
enum PencilGesture {
    enum Action: Equatable {
        case palette, eraser, previous, nothing
    }

    static func action(for preferred: UIPencilPreferredAction) -> Action {
        switch preferred {
        case .switchEraser: .eraser
        case .switchPrevious: .previous
        case .ignore: .nothing
        case .showColorPalette, .showInkAttributes: .palette
        default: unlistedAction(preferred)
        }
    }

    /// The actions iPadOS 17.5 added: the contextual palette opens the palette; a system shortcut is the system's.
    private static func unlistedAction(_ preferred: UIPencilPreferredAction) -> Action {
        if #available(iOS 17.5, *), preferred == .runSystemShortcut {
            return .nothing
        }
        return .palette
    }
}

/// Where the Pencil was over the glass as it was squeezed, in the view, and which way its barrel lay (`InkGesture.barrel`).
struct PencilPose: Equatable {
    var tip: CGPoint?
    var barrel: CGFloat?
}

/// Hears the Pencil's double tap and, on iPadOS 17.5 and later, its squeeze (the Apple Pencil Pro).
@MainActor
final class PencilGestures: NSObject, UIPencilInteractionDelegate {
    /// What a gesture does (ScoreStylus); nothing where no one says.
    var perform: (PencilGesture.Action, PencilPose) -> Void = { _, _ in }

    /// Before iPadOS 17.5: a double tap.
    nonisolated func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        MainActor.assumeIsolated {
            perform(PencilGesture.action(for: UIPencilInteraction.preferredTapAction), PencilPose())
        }
    }

    @available(iOS 17.5, *)
    nonisolated func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        MainActor.assumeIsolated {
            perform(PencilGesture.action(for: UIPencilInteraction.preferredTapAction), Self.pose(tap.hoverPose))
        }
    }

    /// A squeeze acts once it is let go.
    @available(iOS 17.5, *)
    nonisolated func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        MainActor.assumeIsolated {
            guard squeeze.phase == .ended else { return }
            perform(PencilGesture.action(for: UIPencilInteraction.preferredSqueezeAction), Self.pose(squeeze.hoverPose))
        }
    }

    @available(iOS 17.5, *)
    private static func pose(_ hover: UIPencilHoverPose?) -> PencilPose {
        PencilPose(tip: hover?.location, barrel: hover.flatMap { InkGesture.barrel(azimuth: $0.azimuthAngle, altitude: $0.altitudeAngle) })
    }

    /// Whether the iPad leaves the squeeze to the app's palette.
    static var squeezeOpensPalette: Bool {
        guard #available(iOS 17.5, *) else { return false }
        return PencilGesture.action(for: UIPencilInteraction.preferredSqueezeAction) == .palette
    }
}
