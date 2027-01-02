import SwiftUI

/// What is asked of the musician about a material of the open piece.
enum PolkaMaterialsAsked: Equatable {
    /// Its name; `id` is the original's or the notes', `name` the one it has, empty for none of the musician's.
    case name(id: String, name: String, shown: String)
    case removeRecording(SourceLayers.Original)
    /// The main notes, the piece's PDF kept (IN-17), or others (B-124).
    case removeNotes(SourceLayers.Notes)
}

/// A way to add a material to the open piece.
enum PolkaMaterialWay: String, CaseIterable, Identifiable {
    case pdf, recording, video

    var id: String { rawValue }

    var icon: PolkaIconName {
        switch self {
        case .pdf: .pdf
        case .recording: .wave
        case .video: .play
        }
    }
}

/// What changes the materials of the open piece (PolkaMaterialsKeeper, the library's, for the piece may open again meanwhile): the panel
/// «Материалы пьесы» and a notice's way back ask it, and its questions stand over whichever screen of the piece is on.
@MainActor
protocol PolkaMaterialsKeeping: AnyObject {
    func ask(_ asked: PolkaMaterialsAsked, of materials: PolkaPieceMaterials)
    /// «В списке источников».
    func list(_ id: String, _ listed: Bool, in materials: PolkaPieceMaterials)
    func makeMain(_ notes: SourceLayers.Notes, in materials: PolkaPieceMaterials)
    func add(_ way: PolkaMaterialWay, to materials: PolkaPieceMaterials)
    /// «Вернуть» of what was taken away last.
    func bringBack()
    /// «Вернуть» of notes removed at any time, from the panel.
    func bringBack(_ notes: SourceLayers.RemovedNotes, in materials: PolkaPieceMaterials)
    /// The whole recording read by the scan server, the way `choice` says, and its notes kept in the piece.
    func recognise(_ recording: String, _ choice: FrameChoice, _ account: Account, in materials: PolkaPieceMaterials)
    /// The notes of a stretch read before, `heard` as the facade takes them, kept as the recording's: their id; nil where they were not, which is told.
    func keep(heard: [String: Any], of recording: String, in materials: PolkaPieceMaterials) async -> String?
}

private struct PolkaMaterialsKeeperKey: EnvironmentKey {
    static let defaultValue: (any PolkaMaterialsKeeping)? = nil
}

private struct PolkaOpensMaterialsKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// nil where no library is behind the screen.
    var polkaMaterialsKeeper: (any PolkaMaterialsKeeping)? {
        get { self[PolkaMaterialsKeeperKey.self] }
        set { self[PolkaMaterialsKeeperKey.self] = newValue }
    }

    /// Opens «Материалы пьесы» on the screen it is set for; nil where that has no such panel (a PDF that is not on this iPad).
    var polkaOpensMaterials: (() -> Void)? {
        get { self[PolkaOpensMaterialsKey.self] }
        set { self[PolkaOpensMaterialsKey.self] = newValue }
    }
}

/// «Материалы пьесы ›» at the foot of the list of sources (B-75), «Материалы» in «Ещё» (B-102, PD-06): it closes what it stands in and opens the panel.
struct PolkaMaterialsRow: View {
    let text: UIText
    /// The key of its name.
    var name = "polkaPiece.more.materials"
    let close: () -> Void
    @Environment(\.polkaOpensMaterials) private var open

    var body: some View {
        if let open {
            PolkaMoreRow(title: text[name], sign: .icon(.layers), close: close) {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                open()
            }
            .accessibilityIdentifier("ml-more-materials")
        }
    }
}
