import SwiftUI

/// The places of one label (kit «Полка», «Метки приёмов»; canvas T-03; brief 4.11.11): the label by hand with how
/// many places carry it, «По пьесам» or «По дате», «Идти по метке с первого места» and «Выбрать два места рядом»; then
/// the places under their pieces' titles. A place's row: the musician's name of the phrase or part it is, in pencil,
/// its bars, when the label was put, «Черновик» only where the place has a draft, and the start of the place in notes
/// (the phrases' picture of a start, PolkaExcerptStart, from the piece's file opened beside the screen, LabelNotes). A touch
/// opens the piece at the place and chooses it; while two are being ticked, a touch ticks the row, and «Показать
/// рядом» opens the two side by side. Nothing is counted but the places, and nothing says when to play.
struct PolkaLibraryLabelPlaces: View {
    let label: LabelsAnswer.Label
    @Binding var order: LabelOrder
    @ObservedObject var catalogue: LabelCatalogue
    let text: UIText
    let open: (PolkaLabelArrival) -> Void
    @StateObject private var notes: LabelNotes
    /// The page that draws the rows' starts in notes as pictures, each made once while the list stands: it stands
    /// behind the list, showing nothing (PolkaPicturesPage).
    @StateObject private var pictures = PolkaPicturesPage()
    @State private var places: [LabelPlaceRef] = []
    /// The places ticked for «Два места рядом»; nil while none are being ticked.
    @State private var ticked: [LabelPlaceRef]?
    @Environment(\.colorScheme) private var colorScheme

    init(label: LabelsAnswer.Label, order: Binding<LabelOrder>, catalogue: LabelCatalogue, text: UIText,
         open: @escaping (PolkaLabelArrival) -> Void) {
        self.label = label
        _order = order
        self.catalogue = catalogue
        self.text = text
        self.open = open
        _notes = StateObject(wrappedValue: LabelNotes(language: text.language))
    }

    /// What the list is read for: the label, the order, and the catalogue as it stands (a label put or taken off).
    private struct Asked: Equatable {
        let label: String
        let order: LabelOrder
        let listed: LabelsAnswer
    }

    /// Places that follow one another in one piece, under that piece's title.
    struct Run: Equatable, Identifiable {
        let project: String
        var places: [LabelPlaceRef]
        /// Its first place tells groups of one piece apart (by date a piece may come again).
        var id: LabelPlaceRef { places[0] }
    }

    /// The places as they are listed, each run of one piece's places a group.
    static func groups(_ places: [LabelPlaceRef]) -> [Run] {
        places.reduce(into: [Run]()) { groups, place in
            if groups.last?.project == place.project {
                groups[groups.count - 1].places.append(place)
            } else {
                groups.append(Run(project: place.project, places: [place]))
            }
        }
    }

    /// The places ticked after a touch of `place`: ticked or unticked, never more than two.
    static func ticking(_ place: LabelPlaceRef, in ticked: [LabelPlaceRef]) -> [LabelPlaceRef] {
        if ticked.contains(place) { return ticked.filter { $0 != place } }
        return ticked.count < 2 ? ticked + [place] : ticked
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            header
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PolkaSpace.lg) {
                    ForEach(Self.groups(places)) { group in
                        section(group)
                    }
                }
                .padding(.bottom, PolkaSpace.xl)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(alignment: .topLeading) {
            PolkaPicturesPageView(page: pictures, dark: colorScheme == .dark)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .task(id: Asked(label: label.name, order: order, listed: catalogue.listed)) {
            let read = await catalogue.places(of: label.name, order: order)
            guard !Task.isCancelled else { return }
            places = read
            if let now = ticked { ticked = now.filter(read.contains) }
        }
        .onDisappear(perform: notes.close)
    }

    // MARK: - The header

    private var header: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                Text(label.name).polkaText(PolkaType.handMark.sized(PolkaMeasure.labelTitle)).foregroundStyle(PolkaColor.pencil)
                    .lineLimit(1)
                Text(text.count("polkaPiece.label.places", label.places)).polkaText(PolkaType.caption)
                    .foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            PolkaFlow(spacing: PolkaSpace.md, lineSpacing: PolkaSpace.sm) {
                PolkaSegments(name: text["polkaLibrary.labels.order"],
                              options: [PolkaOption(value: LabelOrder.pieces, title: text["polkaLibrary.labels.order.pieces"]),
                                        PolkaOption(value: LabelOrder.date, title: text["polkaLibrary.labels.order.date"])],
                              selection: $order)
                    .fixedSize()
                if let ticked {
                    Button(text["polkaLibrary.labels.pair.show"]) { showPair(ticked) }
                        .buttonStyle(.polka(.main))
                        .polkaUnavailable(ticked.count == 2 ? nil : text["polkaLibrary.labels.pair.tickTwo"])
                        .accessibilityIdentifier("ml-labels-pair-show")
                    Button(text["polkaLibrary.cancel"]) { self.ticked = nil }.buttonStyle(.polka(.normal))
                } else {
                    Button(text["polkaLibrary.labels.walk"]) { walk(from: places.first) }
                        .buttonStyle(.polka(.normal))
                        .disabled(places.isEmpty)
                        .accessibilityIdentifier("ml-labels-walk")
                    // Not offered for a label on one place: an action that gives nothing is not shown (kit «Недоступное», E-rule19-5).
                    if places.count > 1 {
                        Button(text["polkaLibrary.labels.pair"]) { ticked = [] }
                            .buttonStyle(.polka(.normal))
                            .accessibilityIdentifier("ml-labels-pair")
                    }
                }
            }
            if ticked != nil {
                Text(text["polkaLibrary.labels.pair.tickTwo"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
    }

    /// A place opened at, to walk the label on from: a row touched, or «Идти по метке с первого места».
    private func walk(from place: LabelPlaceRef?) {
        guard let place else { return }
        open(.walk(PolkaLabelWalk(label: label.name, order: order, place: place)))
    }

    /// «Показать рядом»: the two ticked, in the list's order, the first the screen's place.
    private func showPair(_ ticked: [LabelPlaceRef]) {
        let pair = places.filter(ticked.contains)
        guard pair.count == 2 else { return }
        open(.pair(PolkaLabelPair(label: label.name, order: order, places: pair, chosen: 0)))
    }

    // MARK: - The places

    /// A piece's places under its title and whose it is.
    private func section(_ group: Run) -> some View {
        let file = catalogue.file(of: group.project)
        let entry = file.flatMap { file in catalogue.library.entries.first { $0.url == file } }
        return VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                Text(entry?.title ?? "").polkaText(PolkaType.titleItem).foregroundStyle(PolkaColor.ink)
                if let composer = entry?.composer {
                    Text(composer).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            ForEach(group.places, id: \.self) { place in
                row(place, file: file, piece: entry?.title ?? "")
                    .overlay(alignment: .bottom) { PolkaRule() }
            }
        }
        .onAppear { if let file { notes.want(file) } }
    }

    private func row(_ place: LabelPlaceRef, file: URL?, piece title: String) -> some View {
        let read = file.flatMap { notes.pieces[$0] }
        let known = read?.places.place(at: place.ticks)
        // The list knows no pickup's beat: a place from the pickup is written from its bar (E-captions-1).
        let bars = known?.bars.map { barsSpan($0.lowerBound, $0.upperBound, pickupBeat: nil) }
        let spoken = known?.bars.map { barsText($0.lowerBound, $0.upperBound, text) }
        let marked = PolkaLabelWords.day(place.at, language: text.language).map { text.format("polkaLibrary.labels.marked", $0) }
        let on = ticked?.contains(place)
        return Button {
            if let ticked { self.ticked = Self.ticking(place, in: ticked) } else { walk(from: place) }
        } label: {
            HStack(spacing: PolkaSpace.md) {
                if let on { PolkaChoiceMark(chosen: on) }
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    if let name = known?.name, !name.isEmpty {
                        Text(name).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil).lineLimit(1)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
                        if let bars { Text(bars).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit() }
                        if let marked { Text(marked).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
                        if known?.draft == true {
                            Text(text["polkaLibrary.labels.draft"]).polkaText(PolkaType.small).foregroundStyle(PolkaColor.ink)
                                .padding(.horizontal, PolkaSpace.sm)
                                .padding(.vertical, PolkaSpace.xxs)
                                .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
                        }
                    }
                    .lineLimit(1)
                }
                Spacer(minLength: PolkaSpace.sm)
                if let open = read?.open, let span = known?.bars {
                    // As written: the key shown is a choice of the piece's own screen, which the list has not got.
                    PolkaExcerptStart(images: pictures.images, key: PolkaExcerptImages.Key(
                        piece: open, notes: 0, bars: PolkaExcerptImages.Key.start(of: span), semitones: 0, dark: colorScheme == .dark))
                }
                if on == nil { PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted) }
            }
            .padding(.vertical, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaMeasure.labelMenuRow, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaUnavailable(on == false && ticked?.count == 2 ? text["polkaLibrary.labels.pair.twoTicked"] : nil,
                          hint: text[on == nil ? "polkaLibrary.labels.place.hint" : "polkaLibrary.labels.place.tick"])
        .accessibilityLabel([title, known?.name, spoken, marked].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
        .polkaSelected(on == true)
        .accessibilityIdentifier("ml-labels-place")
    }
}
