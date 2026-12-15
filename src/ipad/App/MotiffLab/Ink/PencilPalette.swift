import UIKit

/// What a double tap or a squeeze of the Apple Pencil does (#479 item 8): what the player chose for it in the iPad's
/// Settings › Apple Pencil. Switching to the eraser or to the tool before is done as asked; every palette the iPad offers
/// there (the contextual palette, the colours, the ink's attributes) opens the app's own pencil palette, the tools and
/// the inks in a half circle at the Pencil, since the iPad's own palettes hold PencilKit's tools and not the app's
/// inks. Off and a system shortcut leave the app alone.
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

/// Hears the Pencil's double tap and, on iPadOS 17.5 and later, its squeeze (the Apple Pencil Pro), with where the Pencil
/// is, in the window's coordinates. The iPad gives the hover's place only over the view the interaction is on (the
/// score), so over the piano roll, a drawer or the bars it gave none and the menu opened in a corner of the score (#521 7):
/// once watching a window, the place where the Pencil last hovered over any of it stands in.
@MainActor
final class PencilGestures: NSObject, UIPencilInteractionDelegate {
    var perform: (PencilGesture.Action, CGPoint?) -> Void = { _, _ in }
    /// The window's hover, while this watches it.
    private weak var hover: WindowHover?
    /// Where the Pencil last hovered over the window watched, in its coordinates.
    var hovered: CGPoint? { hover?.place }

    /// Follows the Pencil's hover over the whole window, beside every other gesture; again for another window.
    func watch(_ window: UIWindow?) {
        guard let window, hover?.view !== window else { return }
        hover = WindowHover.on(window)
    }

    /// Before iPadOS 17.5: a double tap, at the Pencil's last hover.
    nonisolated func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
        MainActor.assumeIsolated {
            perform(PencilGesture.action(for: UIPencilInteraction.preferredTapAction), hovered)
        }
    }

    @available(iOS 17.5, *)
    nonisolated func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        MainActor.assumeIsolated {
            perform(PencilGesture.action(for: UIPencilInteraction.preferredTapAction), place(tap.hoverPose, interaction))
        }
    }

    /// A squeeze acts once it is let go.
    @available(iOS 17.5, *)
    nonisolated func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        MainActor.assumeIsolated {
            guard squeeze.phase == .ended else { return }
            perform(PencilGesture.action(for: UIPencilInteraction.preferredSqueezeAction), place(squeeze.hoverPose, interaction))
        }
    }

    /// The Pencil's place: its hover over the interaction's view when the iPad gives it, else where it last hovered.
    @available(iOS 17.5, *)
    private func place(_ pose: UIPencilHoverPose?, _ interaction: UIPencilInteraction) -> CGPoint? {
        guard let pose, let view = interaction.view else { return hovered }
        return view.convert(pose.location, to: nil)
    }
}

/// The Pencil's hover over a whole window, one for the window whichever screen watches it: each score's screen added its
/// own and none took it off, so the window kept one more for every visit to the notes (VIEW-02, #681).
@MainActor
private final class WindowHover: UIHoverGestureRecognizer, UIGestureRecognizerDelegate {
    /// Where the Pencil last hovered over the window, in its coordinates.
    var place: CGPoint?

    /// The window's hover, put on it the first time; a screen that starts watching has no place yet.
    static func on(_ window: UIWindow) -> WindowHover {
        if let found = window.gestureRecognizers?.lazy.compactMap({ $0 as? WindowHover }).first {
            found.place = nil
            return found
        }
        let hover = WindowHover(target: nil, action: nil)
        hover.addTarget(hover, action: #selector(moved))
        hover.delegate = hover
        hover.cancelsTouchesInView = false
        window.addGestureRecognizer(hover)
        return hover
    }

    @objc private func moved() {
        if state == .began || state == .changed { place = location(in: nil) }
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

/// The pencil palette asked for by the Pencil: where it hovered, in the window's coordinates, or nil when the iPad does
/// not know (then the palette opens under the bar's right end).
struct PencilPaletteCall: Equatable {
    var at: CGPoint?
}

extension PenHolder {
    /// What a double tap or a squeeze does: the palette opens (or closes again), or the tool switches. Nothing in concert
    /// mode, where the marks are shown and not changed (spec score-reading §5, E-concert-2).
    func pencilGesture(_ action: PencilGesture.Action, at point: CGPoint?) {
        guard !PageViewModel.shared.concertShown else { return }
        switch action {
        case .palette:
            pencilPalette = pencilPalette == nil ? PencilPaletteCall(at: point) : nil
        case .eraser:
            // Outside the Pen the eraser comes on with the Pen, so the switch is seen and the Pencil erases at once (#511 4.2).
            if penOn || pen.active != .eraser { pen.toggleEraser() }
            penOn = true
        case .previous:
            // The tool before while the Pen is on; outside it the Pen comes on, with the tool it had.
            if penOn { pen.choosePrevious() } else { penOn = true }
        case .nothing:
            break
        }
    }

    /// A tool chosen in the pencil palette: the Pen comes on with it, so the Pencil writes with it at once. The palette stays
    /// while the player chooses (#543 8); the first touch outside it closes it and writes (PaletteOutside).
    func chooseFromPalette(_ tool: ActiveTool) {
        pen.choose(tool)
        penOn = true
    }

    /// A thickness of the active tool chosen in the pencil palette: the tool stays, the Pen comes on, the palette stays.
    func chooseFromPalette(width: Int) {
        pen.setWidth(width)
        penOn = true
    }

    /// An ink of the pencil chosen in the pencil palette: the tool stays, the Pen comes on, the palette stays.
    func chooseFromPalette(ink: ScoreController.Ink) {
        pen.setInk(ink)
        penOn = true
    }

    /// A colour of the colour bars chosen in the pencil palette (finding 31): the tool stays, the Pen comes on, the
    /// palette stays.
    func chooseFromPalette(barColour: HighlightInk) {
        pen.setBarColour(barColour)
        penOn = true
    }

    /// A setting chosen in the pencil palette, whichever it is.
    func chooseFromPalette(_ setting: PaletteSetting) {
        switch setting {
        case let .ink(ink): chooseFromPalette(ink: ink)
        case let .barColour(colour): chooseFromPalette(barColour: colour)
        case let .width(width): chooseFromPalette(width: width)
        }
    }
}

/// A setting of the active tool on the pencil palette's outer half circle (#495 UX-06): an ink of the pencil, a colour of
/// the colour bars (finding 31) or a thickness.
enum PaletteSetting: Hashable {
    case ink(ScoreController.Ink)
    case barColour(HighlightInk)
    case width(Int)
}
