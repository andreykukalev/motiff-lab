import SwiftUI

/// How far the reading of a PDF's notes is, in the row of its piece (canvas L2-09; kit rules, «Библиотека: плотный список»):
/// `words` in the composer's place, in any list, and what the button offers in the list «iPad прочитает ноты».
struct PolkaLibraryReading: Equatable {
    enum Offer: Equatable {
        case read, cancel
    }

    var words: String?
    var offer: Offer?

    /// `mark`: what the check says of the PDF. `reading`: nil while none was asked for.
    @MainActor
    static func of(_ reading: PdfNotesReading?, _ mark: PdfMark?, _ text: UIText) -> PolkaLibraryReading {
        of(reading?.step ?? PdfNotesReading.Step.none, page: reading?.page ?? 1, count: reading?.count ?? 1, sent: reading?.sentPercent, mark, text)
    }

    static func of(_ step: PdfNotesReading.Step, page: Int, count: Int, sent: Int? = nil, _ mark: PdfMark?, _ text: UIText) -> PolkaLibraryReading {
        let readable = if case .checked(let check) = mark { check.isReadable } else { false }
        let reading = sent.map { text.format("polkaLibrary.reading.sent", String($0)) }
            ?? text.format("polkaLibrary.reading.page", String(page), String(count))
        switch step {
        case .none, .looking, .offered: return PolkaLibraryReading(offer: readable ? .read : nil)
        case .queued: return PolkaLibraryReading(words: text["polkaPdf.notes.queued"], offer: .cancel)
        case .reading: return PolkaLibraryReading(words: reading, offer: .cancel)
        case .placing: return PolkaLibraryReading(words: reading)
        // A PDF that was not found says so itself.
        case .failed: return PolkaLibraryReading(words: mark == .away ? nil : text["polkaPdf.notes.failed"], offer: readable ? .read : nil)
        case .unsent: return PolkaLibraryReading(words: text["polkaPdf.scan.failed"], offer: readable ? .read : nil)
        case .refused, .ready: return PolkaLibraryReading()
        }
    }
}

/// «Прочитать ноты» of a row, or «Отменить» in its place once they are asked for.
struct PolkaLibraryReadButton: View {
    let entry: LibraryEntry
    let offer: PolkaLibraryReading.Offer
    let text: UIText
    @EnvironmentObject private var readings: PdfNotesReadings

    /// The rows' heads leave this room over the button and «⋯».
    static let side = PolkaLibraryMeasure.readButton + PolkaSpace.xs + PolkaSize.touchMin + PolkaSpace.xxs

    private var words: String { text[offer == .read ? "polkaPdf.notes.read" : "polkaLibrary.reading.cancel"] }

    var body: some View {
        Button {
            switch offer {
            case .read: readings.start(entry)
            case .cancel: readings.reading(of: entry)?.stop()
            }
        } label: {
            Text(words).frame(minWidth: PolkaLibraryMeasure.readButton - 2 * PolkaSpace.sm)
        }
        .buttonStyle(.polka(.normal, place: .panel, sides: PolkaSpace.sm))
        .accessibilityLabel(text.format(offer == .read ? "polkaLibrary.reading.read.spoken" : "polkaLibrary.reading.cancel.spoken", entry.title))
        .accessibilityInputLabels([words])
        .accessibilityIdentifier(offer == .read ? "ml-library-read" : "ml-library-read-cancel")
    }
}
