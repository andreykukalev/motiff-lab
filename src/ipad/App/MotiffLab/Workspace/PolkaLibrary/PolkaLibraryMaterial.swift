import SwiftUI

/// The list «Материалы» (kit rules, «Библиотека: плотный список»; canvas L2-07, L2-08, L2-10): the pieces that are only a
/// PDF, and those of them whose notes the iPad reads, each with how many the library has. The second grows by itself while
/// the PDFs are being checked (`PdfChecks`).
struct PolkaLibraryMaterialPlate: View {
    let entries: [LibraryEntry]
    @ObservedObject var checks: PdfChecks
    @Binding var chosen: LibraryMaterial?
    let text: UIText

    var body: some View {
        PolkaOvalMenu(caption: text["polkaLibrary.materials.caption"], value: Self.value(chosen, text), on: chosen != nil) {
            Picker(text["polkaLibrary.materials.caption"], selection: $chosen) {
                item(text["polkaLibrary.any"], entries.count).tag(LibraryMaterial?.none)
                ForEach(LibraryMaterial.allCases, id: \.self) { material in
                    item(text["polkaLibrary.materials." + material.rawValue], entries.filter { checks.marks.holds(material, $0) }.count)
                        .tag(LibraryMaterial?.some(material))
                }
            }
        }
    }

    /// What the plate says is chosen: «только PDF», «iPad прочитает» or «все».
    static func value(_ material: LibraryMaterial?, _ text: UIText) -> String {
        material.map { text["polkaLibrary.materials.\($0.rawValue).value"] } ?? text["polkaLibrary.any.value"]
    }

    /// The system's menu has no column for a number: it stands after the words.
    private func item(_ words: String, _ count: Int) -> Text {
        Text(words + PolkaLibraryFactsWords.separator + String(count))
    }
}

/// What a row says of a PDF without notes (canvas L2-11): what the iPad would read of it, as «Распознать ноты» says inside
/// the piece. Nil while it is not checked, and for a piece with notes.
enum PolkaLibraryPdfWords {
    static func of(_ mark: PdfMark?, _ text: UIText) -> String? {
        switch mark {
        case nil: nil
        case .away?: text["polkaLibrary.pdf.away"]
        case .checked(let check)?:
            switch check.kind {
            case .part: text.format("polkaLibrary.pdf.part", text.count("polkaLibrary.pdf.pages", check.read.count), String(check.pages))
            case .whole, .scan, .unreadable, .text: text["polkaLibrary.pdf." + check.kind.rawValue]
            }
        }
    }
}

/// The checks of the PDFs and the readings of their notes over the app's root: for the rows to say; the checks
/// at rest while a piece is on the screen or being opened (E-polka-library-18). `away` is the piece just opened whose PDF is not here.
struct PolkaPdfChecksHost: ViewModifier {
    let checks: PdfChecks
    let readings: PdfNotesReadings
    let away: AwayPrompt?
    let isResting: Bool

    func body(content: Content) -> some View {
        content
            .environmentObject(checks)
            .environmentObject(readings)
            .onChange(of: isResting, initial: true) { _, resting in checks.isResting = resting }
            .onChange(of: away?.id) { _, _ in
                if let away, away.reason.isAway { checks.isNotHere(away.url) }
            }
    }
}
