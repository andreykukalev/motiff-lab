import SwiftUI

/// The plate «Материалы» (kit rules, «Библиотека: плотный список»; canvas L2-07, L2-08): what the pieces shown hold; it
/// opens the list of what they can (`PolkaLibraryMaterialList`), which a choice closes.
struct PolkaLibraryMaterialPlate: View {
    let entries: [LibraryEntry]
    let checks: PdfChecks
    @Binding var chosen: LibraryMaterial?
    let text: UIText
    @State private var open = false

    var body: some View {
        let value = Self.value(chosen, text)
        Button { open = true } label: {
            PolkaOvalFace(caption: text["polkaLibrary.materials.caption"], value: value)
        }
        .buttonStyle(PolkaOvalStyle(on: chosen != nil, sides: 0))
        .animation(nil, value: value)
        .accessibilityLabel(text["polkaLibrary.materials.caption"])
        .accessibilityValue(value)
        .polkaPopover(isPresented: $open) {
            PolkaLibraryMaterialList(entries: entries, checks: checks, chosen: chosen, text: text) {
                open = false
                chosen = $0
            }
            .modifier(PolkaLibraryPopoverWidth(width: PolkaLibraryMeasure.materialsList))
        }
    }

    /// What the plate says is chosen: «ноты», «только PDF», «iPad прочитает» or «все».
    static func value(_ material: LibraryMaterial?, _ text: UIText) -> String {
        material?.value(text) ?? text["polkaLibrary.any.value"]
    }
}

extension LibraryMaterial {
    /// Its name in the list.
    func title(_ text: UIText) -> String { text["polkaLibrary.material." + rawValue] }

    /// Its name on the plate, after «Материалы:».
    func value(_ text: UIText) -> String { text["polkaLibrary.material." + rawValue + ".value"] }
}

/// The list «Материалы» (canvas L2-08, L2-10): all the pieces, the row's five signs named in words and, under a line, the
/// PDFs without notes and those of them whose notes the iPad reads, each with how many the library has, the chosen one
/// ticked. The last grows by itself while the PDFs are being checked (`PdfChecks`).
struct PolkaLibraryMaterialList: View {
    let entries: [LibraryEntry]
    @ObservedObject var checks: PdfChecks
    let chosen: LibraryMaterial?
    let text: UIText
    let choose: (LibraryMaterial?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(nil)
            ForEach(LibraryMaterial.signs, id: \.self) { row($0) }
            PolkaRule().padding(.horizontal, PolkaSpace.sm).padding(.vertical, PolkaSpace.xs)
            row(.onlyPdf)
            row(.readable)
        }
    }

    private func row(_ material: LibraryMaterial?) -> some View {
        let count = material.map { material in entries.filter { checks.marks.holds(material, $0) }.count } ?? entries.count
        let on = material == chosen
        return Button { choose(material) } label: {
            HStack(spacing: PolkaSpace.sm) {
                ZStack {
                    if on {
                        PolkaIcon(.check, size: PolkaMeasure.iconMedium)
                    } else if let material {
                        PolkaLibraryMaterialSign(material: material, size: PolkaMeasure.iconMedium)
                    }
                }
                .frame(width: PolkaLibraryMeasure.materialSlot)
                Text(material?.title(text) ?? text["polkaLibrary.any"]).polkaText(on ? PolkaType.preset : PolkaType.cardComposer).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(String(count)).polkaText(PolkaType.small).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.xs)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
            .background(on ? PolkaColor.surface3 : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(material?.title(text) ?? text["polkaLibrary.any"])
        .accessibilityValue(text.count("polkaLibrary.pieces", count))
        .polkaSelected(on)
    }
}

/// A material's sign, in a row of the library and in the list that names it; the PDFs without notes have none.
struct PolkaLibraryMaterialSign: View {
    let material: LibraryMaterial
    let size: CGFloat

    var body: some View {
        switch material {
        case .notes: PolkaIcon(.note, size: size)
        case .pdf: PolkaSign(.pdfMark, size: CGSize(width: size * PolkaLibraryMeasure.pdfMarkShape, height: size))
        case .recording: PolkaIcon(.wave, size: size)
        case .drafts: PolkaIcon(.draft, size: size)
        case .marks: PolkaIcon(.pencil, size: size)
        case .onlyPdf, .readable: EmptyView()
        }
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
