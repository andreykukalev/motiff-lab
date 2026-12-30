import SwiftUI

/// A piece in the library, a row of the dense list (kit rules, «Библиотека: плотный список», 29.12; canvas L2-01…L2-05,
/// L2-10): its whole title (a long one in two lines, the row then higher) over its composer and, for a PDF without notes,
/// what the iPad would read of it, what it has as five signs in
/// places of their own, faint where it has none (`PolkaLibraryMaterials`), where it was left, and «⋯» with `more`. The
/// piece opened last stands on `band` with «Открыта» after its title. `compact` (under 640, and at the accessibility text
/// sizes), the signs of what it has follow the composer and the place ends the second line. Where it was left is asked
/// for as the row comes into view (`PolkaLibraryFacts`). A tap opens the piece where it was left; while pieces are chosen
/// («Выбрать») a circle leads the row, a tap ticks it and «⋯» is hidden. While its notes are read from its PDF that stands
/// in the composer's place; `reads`, in the list «iPad прочитает ноты» (L2-09), «Прочитать ноты» stands before «⋯», under the
/// words of a compact row, in place of the signs. No picture and no geometry is read here: 214 of them scroll within the budget (docs/performance.md).
struct PolkaLibraryRow: View {
    let entry: LibraryEntry
    let compact: Bool
    let place: PolkaLibraryRowPlace
    /// The piece opened last.
    var open = false
    /// The words searched for, marked in the title and the composer.
    var marked: [String] = []
    /// Ticked or not while pieces are chosen; nil otherwise.
    var choice: Bool?
    var reads = false
    let text: UIText
    let act: () -> Void
    /// What «⋯» offers, in the kit's order.
    let more: [PolkaAction]
    @EnvironmentObject private var facts: PolkaLibraryFacts
    @EnvironmentObject private var checks: PdfChecks
    @EnvironmentObject private var readings: PdfNotesReadings
    @Environment(\.dynamicTypeSize) private var typeSize

    private var left: PolkaLibraryFactsWords.Place {
        PolkaLibraryFactsWords.place(facts.cards[entry.url], entry: entry, text: text)
    }

    /// How far the notes are; nothing for a piece that has them.
    private var reading: PolkaLibraryReading {
        guard entry.pdf != nil else { return PolkaLibraryReading() }
        return PolkaLibraryReading.of(readings.reading(of: entry), checks.marks.of(entry), text)
    }

    var body: some View {
        PolkaLibraryRowFrame(place: place, chosen: choice, open: open, height: reads ? PolkaLibraryMeasure.readRow : PolkaSize.libraryRow,
                             spoken: entry.composer.map { text.format("polkaLibrary.row.spoken", entry.title, $0) } ?? entry.title,
                             described: described, act: act) {
            if compact { small } else { columns }
        } side: {
            if choice == nil { // E-polka-library-6
                HStack(spacing: PolkaSpace.xs) {
                    // Its room is kept where there is nothing to press, for the rows to stand.
                    if reads, !compact { ZStack { read }.frame(minWidth: PolkaLibraryMeasure.readButton) }
                    PolkaLibraryMoreButton(title: entry.title, actions: more, text: text).foregroundStyle(PolkaColor.textMuted)
                }
            }
        } foot: {
            if reads, compact, choice == nil {
                ZStack { read }.frame(minHeight: PolkaSize.controlCompact).padding(.leading, PolkaSpace.lg).padding(.bottom, PolkaSpace.sm)
            }
        }
        .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
        .onAppear { if entry.pdf != nil { checks.row(of: entry.url, inView: true) } }
        .onDisappear { if entry.pdf != nil { checks.row(of: entry.url, inView: false) } }
    }

    @ViewBuilder private var read: some View {
        if let offer = reading.offer, readings.mayKeep(entry) { PolkaLibraryReadButton(entry: entry, offer: offer, text: text) }
    }

    private var columns: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                title
                if let words = reading.words {
                    ofReading(words)
                } else if entry.composer != nil || pdfWords != nil {
                    HStack(spacing: 0) {
                        composer
                        ofPdf(after: entry.composer)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !reads { PolkaLibraryMaterials(sources: entry.sources) }
            PolkaLibraryPlace(place: left, text: text)
                .frame(width: reads ? PolkaLibraryMeasure.readPlace : PolkaLibraryMeasure.placeColumn, alignment: .leading)
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            title
            // At the accessibility sizes the PDF's words have a line of their own: beside a composer they would be cut.
            if typeSize.isAccessibilitySize {
                if let words = reading.words { ofReading(words) } else { ofPdf(after: nil) }
            }
            HStack(spacing: PolkaSpace.sm) {
                HStack(spacing: 0) {
                    if typeSize.isAccessibilitySize {
                        if reading.words == nil { composer }
                    } else if let words = reading.words {
                        ofReading(words)
                    } else {
                        composer
                        ofPdf(after: entry.composer)
                    }
                }
                // The place gives way to how far the notes are, but not to the composer.
                .layoutPriority(reading.words == nil ? -1 : 1)
                PolkaLibraryMaterials(sources: entry.sources, small: true)
                Spacer(minLength: PolkaSpace.sm)
                PolkaLibraryPlace(place: left, text: text)
            }
        }
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(PolkaLibraryMarked.attributed(entry.title, marked))
                .polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink).lineLimit(2)
            if open { PolkaLibraryOpenPill(words: text["polkaLibrary.open"]) }
        }
    }

    /// What the iPad would read of a PDF without notes, and that it has, while the piece stays in the list of those; nil for
    /// any other piece.
    private var pdfWords: String? {
        if reads, entry.pdf == nil { return text["polkaLibrary.material.scanned"] }
        return PolkaLibraryPdfWords.of(checks.marks.of(entry), text)
    }

    private func ofReading(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.cardKey.strong).foregroundStyle(PolkaColor.brassText).monospacedDigit()
            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
    }

    /// Those words in the composer's grey, after the composer (canvas L2-07, L2-11).
    @ViewBuilder private func ofPdf(after composer: String?) -> some View {
        if let words = pdfWords {
            Text((composer == nil ? "" : PolkaLibraryFactsWords.separator) + words)
                .polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .layoutPriority(1)
        }
    }

    /// The composer; a piece without one has its title alone, in the middle of the row.
    private var composer: (some View)? {
        entry.composer.map { name in
            Text(PolkaLibraryMarked.attributed(name, marked))
                .polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
        }
    }

    /// The row's description for VoiceOver (kit rules, «Доступность»): what the piece has, where it was left, whether it is
    /// the open one.
    private var described: String {
        [reading.words ?? "", LibrarySource.cardWords(entry.sources, pdf: entry.pdf == nil ? nil : pdfWords, text),
         PolkaLibraryFactsWords.spoken(left, text: text),
         open ? text["polkaLibrary.open"] : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// «Открыта» or «Звучит» on `context-chip`: after the title of the piece opened last, and first in its strip.
struct PolkaLibraryOpenPill: View {
    let words: String

    var body: some View {
        Text(words)
            .polkaText(PolkaType.shelfLabel).lineLimit(1).fixedSize()
            // The plate is light in the dark theme too, so its words stay dark.
            .foregroundStyle(PolkaColor.onBrass)
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.xs)
            .background(PolkaColor.contextChip, in: RoundedRectangle(cornerRadius: PolkaLibraryMeasure.pillRadius))
    }
}

/// What a piece has (kit rules, «Материалы»): the notes, the PDF, a recording, a draft and marks, each sign in its own
/// place, faint where the piece has none; `small`, only what it has. VoiceOver hears them in the row's description.
struct PolkaLibraryMaterials: View {
    let sources: [LibrarySource]
    var small = false

    /// The five places side by side and the room after them.
    static let width = PolkaLibraryMeasure.materialSlot * CGFloat(Material.allCases.count) + PolkaSpace.md

    /// The five places in their order.
    enum Material: CaseIterable {
        case notes, pdf, recording, draft, marks

        /// Whether a piece of `sources` has it: notes wherever they came from, photos of pages as the PDF they are read as.
        func isIn(_ sources: [LibrarySource]) -> Bool {
            switch self {
            case .notes: sources.contains(.notes)
            case .pdf: sources.contains(.pdf) || sources.contains(.photos)
            case .recording: sources.contains(.recording)
            case .draft: sources.contains(.drafts)
            case .marks: sources.contains(.marks)
            }
        }
    }

    var body: some View {
        HStack(spacing: small ? PolkaSpace.xs : 0) {
            ForEach(Material.allCases, id: \.self) { material in
                let has = material.isIn(sources)
                if has || !small {
                    sign(material, size: small ? PolkaLibraryMeasure.materialSmall : PolkaMeasure.iconMedium)
                        .opacity(has ? 1 : PolkaLibraryMeasure.missing)
                        .frame(width: small ? nil : PolkaLibraryMeasure.materialSlot)
                }
            }
        }
        .foregroundStyle(PolkaColor.text2)
        .padding(.trailing, small ? 0 : PolkaSpace.md)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func sign(_ material: Material, size: CGFloat) -> some View {
        switch material {
        case .notes: PolkaIcon(.note, size: size)
        case .pdf: PolkaSign(.pdfMark, size: CGSize(width: size * PolkaLibraryMeasure.pdfMarkShape, height: size))
        case .recording: PolkaIcon(.wave, size: size)
        case .draft: PolkaIcon(.draft, size: size)
        case .marks: PolkaIcon(.pencil, size: size)
        }
    }
}

/// Where a piece was left, in its column or at the end of a compact row: nothing for one never opened; a recording's time
/// after its sign; the musician's own name of a place in their hand.
struct PolkaLibraryPlace: View {
    let place: PolkaLibraryFactsWords.Place
    let text: UIText

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            if case .recording = place { PolkaIcon(.wave, size: PolkaLibraryMeasure.materialSmall) }
            PolkaLibraryFactsWords.placeText(place, text: text).monospacedDigit().lineLimit(1).truncationMode(.tail)
        }
        .foregroundStyle(PolkaColor.text2)
    }
}

/// The columns' names over a sheet (canvas L2-01, IN-42): «Пьеса», or the group's name and count (kit rules, «Группы»),
/// then the row's own `columns`, `side` before the sheet's end. The columns' names are the eyes': VoiceOver hears each row
/// whole.
struct PolkaLibraryColumnHeads: View {
    struct Column: Hashable {
        let name: String
        /// Nil: as wide as the name.
        var width: CGFloat?
        /// How far into the column its values begin.
        var inset: CGFloat = 0
    }

    /// The group's name and count; nil for a sheet of its own.
    var group: (name: String, count: String)?
    let first: String
    let columns: [Column]
    var side = PolkaSize.touchMin + PolkaSpace.xxs

    /// The columns of a piece's row, `reads` with the button.
    static func ofPieces(compact: Bool, reads: Bool, text: UIText) -> [Column] {
        let width = reads ? PolkaLibraryMeasure.readPlace : PolkaLibraryMeasure.placeColumn
        let place = Column(name: text["polkaLibrary.column.place"], width: compact ? nil : width)
        if compact || reads { return [place] }
        return [Column(name: text["polkaLibrary.column.materials"], width: PolkaLibraryMaterials.width,
                       inset: (PolkaLibraryMeasure.materialSlot - PolkaMeasure.iconMedium) / 2), place]
    }

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 0) {
            Group {
                if let group {
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        Text(group.name).font(PolkaType.titlePanel.sized(PolkaLibraryMeasure.titleSize).font).foregroundStyle(PolkaColor.ink)
                        Text(group.count).polkaText(PolkaType.caption)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isHeader)
                } else {
                    Text(first).polkaText(PolkaType.cardPlaceLabel).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(columns, id: \.self) { column in
                Text(column.name).polkaText(PolkaType.cardPlaceLabel).fixedSize()
                    .padding(.leading, column.inset)
                    .frame(width: column.width, alignment: .leading)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(PolkaColor.textMuted)
        .lineLimit(1)
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, side)
        .padding(.bottom, PolkaSpace.xs)
        .frame(minHeight: PolkaLibraryMeasure.columnsHead, alignment: .bottom)
        .padding(.top, group == nil ? 0 : PolkaSpace.sm)
    }
}

/// The circle at a row's start while pieces are chosen: `control-border` round `paper`, ticked `ink` with a white tick.
struct PolkaLibraryCheck: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? PolkaColor.ink : PolkaColor.paper)
            Circle().strokeBorder(on ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaMeasure.selectedBorder)
            if on { PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.paper) }
        }
        .frame(width: PolkaLibraryMeasure.check, height: PolkaLibraryMeasure.check)
        .accessibilityHidden(true)
    }
}

extension LibrarySource {
    /// What VoiceOver says a piece has (Andrei's answer 7 of 17.12): its materials in their
    /// order, the notes named by where they came from in place of «Ноты» («Ноты распознаны» from a scan or photos, «Ноты
    /// из записи» from a recording heard), the guitar's draft left out (it leaves the app in 2.0, 0041).
    static func onCard(_ sources: [LibrarySource]) -> [LibrarySource] {
        let named = sources.contains(.scanned) || sources.contains(.heard)
        return sources.filter { $0.polkaWords != nil && !(named && $0 == .notes) }
    }

    /// The materials in words, for VoiceOver: «PDF, Ноты распознаны»; right after «PDF» what is said of it (`pdf`).
    static func cardWords(_ sources: [LibrarySource], pdf: String? = nil, _ text: UIText) -> String {
        onCard(sources).flatMap { source in [source.polkaWords.map { text[$0] }, source == .pdf ? pdf : nil].compactMap { $0 } }.joined(separator: ", ")
    }

    /// The material's word, its key.
    var polkaWords: String? {
        switch self {
        case .pdf: "polkaLibrary.material.pdf"
        case .notes: "polkaLibrary.material.notes"
        case .scanned: "polkaLibrary.material.scanned"
        case .heard: "polkaLibrary.material.heard"
        case .recording: "polkaLibrary.material.recording"
        case .photos: "polkaLibrary.material.photos"
        case .midi: "polkaLibrary.material.midi"
        case .marks: "polkaLibrary.material.marks"
        case .drafts: "polkaLibrary.material.drafts"
        case .guitar: nil
        }
    }
}
