import Foundation

/// The inks a highlight is laid in (facade `highlight.add` colour; the names are the project file's): the amber
/// highlighter's first, then the pencil inks. The one list of them, for the marks' shelf (Marks) and the pen's colour bars
/// (Ink, finding 31). Their colours are the interface's (the old kit's in `PlatformMeasures.swift`).
enum HighlightInk: String, CaseIterable, Equatable, Sendable {
    case amber, carmine, forest, ochre
}
