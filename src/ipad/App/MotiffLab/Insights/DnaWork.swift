import SwiftUI

/// The work strip (v1.15 «Полоса работы», the lead's choice of the designer's variant 3, product/research/difficulty-2026-12-07;
/// Andrei 2026-12-07 19:39Z: how much real work the piece holds, and where): the first row of «Знакомство», on the map's bar
/// axis. A cell per bar (new material dark, repeats light; one tone for notes heard in a recording), the form's letters
/// above, the main places of work numbered over a bracket, smaller ones as dots, the peak under it; then music-core's
/// verdict, a row per main place with «В нотах» and «Медленно», the smaller places, what to doubt and «Как посчитано».
/// Every word is music-core's (`dna` "work"); nothing is measured here. On a guitar version the places, which are the
/// piano's hands, are left out, as «Как сыграть» leaves out its jumps (E-map-11).
extension DnaScreen {
    @ViewBuilder var work: some View {
        if let work = map.work {
            let places = guitar ? [] : work.places
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                        pointName(text["map.work"])
                        if work.repeatsCounted { workLegend }
                    }
                    .frame(width: nameWidth, alignment: .leading)
                    GeometryReader { proxy in
                        strip(work, places, width: proxy.size.width)
                    }
                    .frame(height: DnaWork.stripHeight)
                }
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                    if guitar {
                        if work.repeatsCounted {
                            caption(text.format("map.newOf", String(map.newBarCount), String(map.barCount)))
                        }
                    } else {
                        (Text(work.head).fontWeight(.semibold) + Text(" " + work.text))
                            .dsType(.body).fixedSize(horizontal: false, vertical: true)
                        ForEach(places.filter(\.main)) { place in workRow(place) }
                        workNotes(work, places)
                    }
                }
                .padding(.leading, nameWidth)
                .frame(maxWidth: nameWidth + wordsWidth, alignment: .leading)
            }
            .id(text["map.work"])
        }
    }

    /// «новое», «повтор»: the cells' two tones, under the row's name.
    private var workLegend: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            ForEach([("ink-2", "map.workNew"), ("hairline-strong", "map.workRepeat")], id: \.1) { swatch in
                HStack(spacing: CGFloat.ds("s-1")) {
                    Rectangle().fill(Color.ds(swatch.0)).frame(width: CGFloat.ds("s-2"), height: CGFloat.ds("s-2"))
                    Text(text[swatch.1]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// The strip: the letters, the numbers over their brackets and the dots, the cells, the first and last bar and the peak.
    private func strip(_ work: DnaMap.Work, _ places: [DnaMap.Work.Place], width: CGFloat) -> some View {
        let cells = DnaWork.cells(map, width: width, toned: work.repeatsCounted)
        let main = places.filter(\.main)
        let centres = DnaWork.spread(main.map { place in
            map.span(place.firstBar, place.lastBar).map { (x($0.lowerBound, width) + x($0.upperBound, width)) / 2 } ?? 0
        }, width: width, size: CGFloat.ds("h-touch") / 2)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(DnaWork.letters(map, width: width).enumerated()), id: \.offset) { _, letter in
                Text(letter.label).dsType(.caption).foregroundStyle(Color.ds("ink-2")).offset(x: letter.x, y: 0)
            }
            .accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                Cells(rects: cells.new).fill(Color.ds("ink-2"))
                Cells(rects: cells.repeated).fill(Color.ds("hairline-strong"))
            }
            .offset(y: DnaWork.cellsTop)
            .accessibilityElement()
            .accessibilityLabel(work.repeatsCounted ? text.format("map.newOf", String(map.newBarCount), String(map.barCount)) : text["map.work"])
            ForEach(places.filter { !$0.main }) { place in
                if let span = map.span(place.firstBar, place.lastBar) {
                    Circle()
                        .strokeBorder(Color.ds("ink-2"), style: StrokeStyle(lineWidth: 1, dash: place.inferred ? [2, 2] : []))
                        .frame(width: CGFloat.ds("s-2"), height: CGFloat.ds("s-2"))
                        .offset(x: (x(span.lowerBound, width) + x(span.upperBound, width)) / 2 - CGFloat.ds("s-1"), y: DnaWork.cellsTop - CGFloat.ds("s-3"))
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(main.enumerated()), id: \.element.id) { index, place in
                if let span = map.span(place.firstBar, place.lastBar) {
                    let on = heard == span
                    Rectangle().fill(Color.ds(on ? "accent" : "ink"))
                        .frame(width: max(2, x(span.upperBound, width) - x(span.lowerBound, width)), height: 2)
                        .offset(x: x(span.lowerBound, width), y: DnaWork.cellsTop - CGFloat.ds("s-1"))
                        .accessibilityHidden(true)
                    placeNumber(place, on: on) { tap(span) }
                        .offset(x: centres[index] - CGFloat.ds("h-touch") / 2, y: DnaWork.numbersTop)
                }
            }
            stripFoot(width)
        }
        .frame(width: width, height: DnaWork.stripHeight, alignment: .topLeading)
    }

    /// The first and last bar at the ends, and «вершина» under the peak's bars.
    private func stripFoot(_ width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Text(String(map.firstBar)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            Text(String(map.lastBar)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .frame(width: width, alignment: .trailing)
            if let peak = map.peak, let span = map.span(peak.firstBar, peak.lastBar) {
                let left = x(span.lowerBound, width)
                let wide = max(CGFloat.ds("s-8") * 2, x(span.upperBound, width) - left)
                Text(text["map.peakMark"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .frame(width: wide)
                    .overlay(alignment: .top) { Rectangle().fill(Color.ds("hairline-strong")).frame(height: 1) }
                    .offset(x: min(max(0, left), max(0, width - wide)))
                    .accessibilityLabel(peak.text)
            }
        }
        .offset(y: DnaWork.cellsTop + DnaWork.cellHeight + CGFloat.ds("s-1"))
    }

    /// A main place's number in its circle, dashed where the hands are the app's guess, cobalt while its passage plays.
    private func placeNumber(_ place: DnaMap.Work.Place, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(String(place.number))
                .dsType(.label)
                .foregroundStyle(Color.ds(on ? "accent" : "ink"))
                .frame(width: CGFloat.ds("s-6"), height: CGFloat.ds("s-6"))
                .background(Color.ds(on ? "accent-tint" : "surface-2"), in: Circle())
                .overlay(Circle().strokeBorder(Color.ds(on ? "accent" : "ink"), style: StrokeStyle(lineWidth: 1, dash: place.inferred ? [3, 2] : [])))
                .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch")) // E-map-10: a finger's target
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(place.number). \(DnaWork.said(place))")
        .accessibilityHint(text["map.workHint"])
    }

    /// A main place: its number and words (a tap plays it, a second tap opens the notes there), «В нотах» and «Медленно».
    private func workRow(_ place: DnaMap.Work.Place) -> some View {
        let span = map.span(place.firstBar, place.lastBar)
        let on = span != nil && heard == span
        // Wide enough beside the buttons until large Dynamic Type sizes push them under the words.
        let words = Button {
            if let span { tap(span) }
        } label: {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                DnaWork.row(place, bars: bars(place.firstBar, place.lastBar))
                    .dsType(.body).foregroundStyle(Color.ds("ink")).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                if let doubt = place.doubt { caption(doubt) }
            }
            .frame(idealWidth: DnaWork.wordsBeside, maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(text["map.workHint"])
        let actions = HStack(spacing: CGFloat.ds("s-2")) {
            Button(text["dna.inScore"]) { if let span { leave(span, insights: false) } }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            Button {
                guard let span else { return }
                stop() // the map's sound first, as «Сыграть сразу» (E-map-3)
                slowly(span)
            } label: {
                HStack(spacing: CGFloat.ds("s-1")) {
                    Icon(name: "loop", size: CGFloat.ds("icon-s"))
                    Text(text["map.slowly"])
                }
            }
            .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
            .accessibilityHint(text["map.slowlyHint"])
        }
        return HStack(alignment: .top, spacing: CGFloat.ds("s-2")) {
            placeNumber(place, on: on) { if let span { tap(span) } }
                .accessibilityHidden(true) // the row's words say it
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: CGFloat.ds("s-3")) { words; actions.fixedSize() }
                VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) { words; actions }
            }
        }
        .padding(CGFloat.ds("s-1"))
        .background(on ? Color.ds("accent-tint") : .clear, in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
        .disabled(span == nil)
    }

    /// The smaller places, their doubts, what to doubt about the whole strip, and «Как посчитано» opened in place.
    @ViewBuilder private func workNotes(_ work: DnaMap.Work, _ places: [DnaMap.Work.Place]) -> some View {
        if !work.smaller.isEmpty { caption(work.smaller) }
        let doubts = places.filter { !$0.main }.compactMap(\.doubt) + work.caveats
        if !doubts.isEmpty { caption(doubts.joined(separator: " ")) }
        if introOpen.contains("map.workBasis") {
            caption(work.basis)
        } else {
            Button(text["map.workBasis"]) { introOpen.insert("map.workBasis") }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
    }
}

/// The work strip's geometry and words, over the map alone (DnaIntroTests).
enum DnaWork {
    /// A main place's row: where it sits in the form and what happens there, its bars after it, small (Andrei 2026-12-07
    /// 20:53Z); its bars first where music-core names no role (a piece without a form).
    static func row(_ place: DnaMap.Work.Place, bars: String) -> Text {
        place.place.isEmpty
            ? Text(place.bars).fontWeight(.semibold) + Text(" · " + place.what)
            : Text(place.place).fontWeight(.semibold) + Text(": " + place.what) + DnaIntro.small(bars)
    }

    /// The place read out: «Середина раздела B: правая бежит …, такты 31–37».
    static func said(_ place: DnaMap.Work.Place) -> String {
        place.place.isEmpty ? "\(place.bars) · \(place.what)" : "\(place.place): \(place.what), \(place.bars)"
    }

    /// From the strip's top: the letters, the numbers, the cells, then the bar numbers and the peak.
    static let numbersTop: CGFloat = 8
    static let cellsTop: CGFloat = 52
    static let cellHeight: CGFloat = 12
    static let stripHeight: CGFloat = 84
    /// A bar at least this wide is drawn as its own cell with a gap; narrower bars (a long piece on an iPad mini) run
    /// together without gaps, so the dark and light stretches stay readable at any length (E-map-9).
    static let ownCell: CGFloat = 4
    /// The least room between two form letters: a letter that would crowd the one before is left out (E-map-9).
    static let letterRoom: CGFloat = 16
    /// The narrowest a place's words stand beside its buttons before the buttons go under them.
    static let wordsBeside: CGFloat = 280

    /// The cells of the bars, new and repeated, each from its bar's start to its end, a point's gap after it where the bars
    /// are wide enough; every cell in the repeated tone where repeats are not counted (notes heard).
    static func cells(_ map: DnaMap, width: CGFloat, toned: Bool) -> (new: [CGRect], repeated: [CGRect]) {
        guard map.lastBar >= map.firstBar, width > 0 else { return ([], []) }
        let gap: CGFloat = width / CGFloat(map.barCount) >= ownCell ? 1 : 0
        var new: [CGRect] = []
        var repeated: [CGRect] = []
        let fresh = Set(map.newMaterial)
        for number in map.firstBar...map.lastBar {
            guard let span = map.bar(number) else { continue }
            let left = CGFloat(map.fraction(of: span.lowerBound)) * width
            let right = CGFloat(map.fraction(of: span.upperBound)) * width
            let cell = CGRect(x: left, y: 0, width: max(0.5, right - left - gap), height: cellHeight)
            if toned && fresh.contains(number) { new.append(cell) } else { repeated.append(cell) }
        }
        return (new, repeated)
    }

    /// The form's letters at their sections' starts, a letter left out where it would crowd the one before.
    static func letters(_ map: DnaMap, width: CGFloat) -> [(label: String, x: CGFloat)] {
        var shown: [(label: String, x: CGFloat)] = []
        for section in map.form {
            let left = CGFloat(map.fraction(of: section.onset)) * width
            if let last = shown.last, left - last.x < letterRoom { continue }
            shown.append((section.label, left))
        }
        return shown
    }

    /// The numbers' centres moved apart where two would overlap, each at least `2 × size` from the one before and inside
    /// the strip, in order (E-map-10: places a few bars apart on a long piece).
    static func spread(_ centres: [CGFloat], width: CGFloat, size: CGFloat) -> [CGFloat] {
        var placed: [CGFloat] = []
        for centre in centres {
            var at = min(max(centre, size), max(size, width - size))
            if let last = placed.last { at = max(at, last + 2 * size) }
            placed.append(at)
        }
        // Pushed past the end: back from the right, each still 2 × size from the next.
        for index in placed.indices.reversed() {
            let limit = index == placed.count - 1 ? width - size : placed[index + 1] - 2 * size
            placed[index] = max(size, min(placed[index], limit))
        }
        return placed
    }
}

/// The cells of one tone as one shape.
private struct Cells: Shape {
    let rects: [CGRect]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRects(rects)
        return path
    }
}
