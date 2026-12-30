import SwiftUI

/// A piece in the library, a row of the dense list (kit rules, «Библиотека: плотный список», 29.12; canvas L2-01…L2-05,
/// L2-10): its whole title (a long one in two lines, the row then higher) over its composer and, for a PDF without notes,
/// what the iPad would read of it, what it has as five signs in
/// places of their own, faint where it has none (`PolkaLibraryMaterials`), where it was left, and «⋯» with `more`. The
/// piece opened last stands on `band` with «Открыта» after its title. `compact` (under 640, and at the accessibility text
/// sizes), the signs of what it has follow the composer and the place ends the second line. Where it was left is asked
/// for as the row comes into view (`PolkaLibraryFacts`). A tap opens the piece where it was left; while pieces are chosen
/// («Выбрать») a circle leads the row, a tap ticks it and «⋯» is hidden. No picture and no geometry is read here: 214 of
/// them scroll within the budget (docs/performance.md).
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
    let text: UIText
    let act: () -> Void
    /// What «⋯» offers, in the kit's order.
    let more: [PolkaAction]
    @EnvironmentObject private var facts: PolkaLibraryFacts
    @EnvironmentObject private var checks: PdfChecks
    @Environment(\.dynamicTypeSize) private var typeSize

    private var left: PolkaLibraryFactsWords.Place {
        PolkaLibraryFactsWords.place(facts.cards[entry.url], entry: entry, text: text)
    }

    var body: some View {
        PolkaLibraryRowFrame(place: place, chosen: choice, open: open,
                             spoken: entry.composer.map { text.format("polkaLibrary.row.spoken", entry.title, $0) } ?? entry.title,
                             described: described, act: act) {
            if compact { small } else { columns }
        } side: {
            if choice == nil { // E-polka-library-6
                PolkaLibraryMoreButton(title: entry.title, actions: more, text: text).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
        .onAppear { if entry.withoutNotes { checks.row(of: entry.url, inView: true) } }
        .onDisappear { if entry.withoutNotes { checks.row(of: entry.url, inView: false) } }
    }

    private var columns: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                title
                if entry.composer != nil || pdfWords != nil {
                    HStack(spacing: 0) {
                        composer
                        ofPdf(after: entry.composer)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            PolkaLibraryMaterials(sources: entry.sources)
            PolkaLibraryPlace(place: left, text: text)
                .frame(width: PolkaLibraryMeasure.placeColumn, alignment: .leading)
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            title
            // At the accessibility sizes the PDF's words have a line of their own: beside a composer they would be cut.
            if typeSize.isAccessibilitySize { ofPdf(after: nil) }
            HStack(spacing: PolkaSpace.sm) {
                HStack(spacing: 0) {
                    composer
                    if !typeSize.isAccessibilitySize { ofPdf(after: entry.composer) }
                }
                .layoutPriority(-1)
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

    /// What the iPad would read of a PDF without notes; nil for any other piece.
    private var pdfWords: String? { PolkaLibraryPdfWords.of(checks.marks.of(entry), text) }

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
        [LibrarySource.cardWords(entry.sources, pdf: pdfWords, text), PolkaLibraryFactsWords.spoken(left, text: text),
         open ? text["polkaLibrary.open"] : ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// Where a row stands on its sheet: the first and the last round the sheet's corners, all but the last have the line under
/// them.
struct PolkaLibraryRowPlace: Equatable {
    var first = false
    var last = false
}

/// A row's frame: `size.library-row` high at least, on the white sheet of its group, a line under it from the title's edge
/// to the sheet's; the piece opened last on `band`, a ticked one on `surface-selected`, the one under the finger on
/// `surface-2`. The row's button holds `content`; `side` («⋯», «Добавить») stands beside it, a button of its own, so
/// VoiceOver reads the row as a group of the two (kit rules, «Доступность»). A piece of the app's own is a row of the same
/// frame (PolkaLibraryStarters).
struct PolkaLibraryRowFrame<Content: View, Side: View>: View {
    let place: PolkaLibraryRowPlace
    var chosen: Bool?
    var open = false
    var height = PolkaSize.libraryRow
    /// The button's name for VoiceOver («Название, композитор») and its description.
    let spoken: String
    var described = ""
    var hint = ""
    let act: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let side: () -> Side
    @State private var pressed = false

    var body: some View {
        let top = place.first ? PolkaRadius.lg : 0
        let foot = place.last ? PolkaRadius.lg : 0
        let shape = UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: foot, bottomTrailingRadius: foot, topTrailingRadius: top)
        HStack(spacing: 0) {
            Button(action: act) {
                HStack(spacing: PolkaSpace.sm) {
                    if let chosen { PolkaLibraryCheck(on: chosen) }
                    content()
                }
                .padding(.vertical, PolkaSpace.xs)
                .padding(.leading, PolkaSpace.lg)
                .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
                // As high as its words are: offered less, a stack cuts the second line of the title.
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
            }
            .buttonStyle(PolkaLibraryRowPress(pressed: $pressed))
            .accessibilityLabel(spoken)
            .accessibilityValue(described)
            .accessibilityHint(hint)
            .accessibilityAddTraits(chosen == true ? [.isButton, .isSelected] : .isButton)
            side().padding(.trailing, PolkaSpace.xxs)
        }
        .background(tint, in: shape)
        .background(PolkaColor.paper, in: shape)
        .overlay(alignment: .bottom) { if !place.last { PolkaRule().padding(.leading, PolkaSpace.lg) } }
        .accessibilityElement(children: .contain)
    }

    private var tint: Color {
        if pressed { return PolkaColor.surface2 }
        if chosen == true { return PolkaColor.surfaceSelected }
        return open ? PolkaColor.band : Color.clear
    }
}

/// The row's button: its press drawn by the frame under the whole row (`pressed`), its focus ring.
struct PolkaLibraryRowPress: PolkaPressable {
    @Binding var pressed: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        label
            .foregroundStyle(PolkaColor.ink)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xs)
            .onChange(of: state.pressed) { _, now in pressed = now }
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

    /// The columns of a piece's row.
    static func ofPieces(compact: Bool, text: UIText) -> [Column] {
        let place = Column(name: text["polkaLibrary.column.place"], width: compact ? nil : PolkaLibraryMeasure.placeColumn)
        if compact { return [place] }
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
