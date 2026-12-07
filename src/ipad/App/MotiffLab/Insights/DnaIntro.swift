import SwiftUI

/// The map's «Знакомство» and «Сыграть сразу» (v1.15 plan item 4, Andrei 2026-12-07 18:18Z–18:29Z): the piece understood
/// first, as a musician starts one: its key and where it changes, its metre and tempo, the chords it is built on with
/// their functions, what the opening is made of and the form, where the music closes, where it peaks and where a hand
/// jumps (19:36Z, the lead's three); then two or three things to play at once, the left hand's
/// bass first. Only words over music-core's answers (`dna`, `tempo`); what is played is music-core's Try chips and the
/// first idea. Playing it on the notes is the screen's (`playNow`), which closes the map.
extension DnaScreen {
    var intro: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["map.intro"]).overline().accessibilityAddTraits(.isHeader)
            let memo = PieceMemo(map: map, text: text)
            if !memo.key.isEmpty {
                point(text["dna.key"], memo.key) { scrollToLane(text["dna.key"]) }
            }
            if !memo.meter.isEmpty || !memo.tempo.isEmpty {
                point(text["map.meterTempo"], [memo.meter, memo.tempo].filter { !$0.isEmpty }.joined(separator: " · "), action: nil)
                changes
            }
            chordsPoint
            openingPoint
            if !map.form.isEmpty {
                formPoint
            }
            cadencesPoint
            peakPoint
            leapsPoint
            playNowBlock
        }
        .frame(maxWidth: wordsWidth, alignment: .leading)
    }

    /// A point: its name and what the map says, a tap leading to its lane when it has one.
    private func point(_ name: String, _ words: String, action: (() -> Void)?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            pointName(name)
            if let action {
                Button(action: action) { Text(words).dsType(.body).multilineTextAlignment(.leading) }
                    .buttonStyle(.plain)
                    .accessibilityHint(text["map.toLane"])
            } else {
                Text(words).dsType(.body).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A point's name, in the column of the lanes' names.
    private func pointName(_ name: String) -> some View {
        Text(name).dsType(.label).foregroundStyle(Color.ds("ink-2")).frame(width: nameWidth, alignment: .leading)
    }

    /// Where the metre or the tempo changes, each into the notes.
    @ViewBuilder private var changes: some View {
        let meters = DnaIntro.meterChanges(map)
        let tempos = map.tempo?.changes ?? []
        if !meters.isEmpty || !tempos.isEmpty {
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                ForEach(Array(meters.prefix(DnaIntro.mostChanges).enumerated()), id: \.offset) { _, span in
                    inNotes(text.format("map.meterFrom", bars(span.firstBar, span.firstBar), span.signature), bar: span.firstBar)
                }
                ForEach(Array(tempos.prefix(DnaIntro.mostChanges).enumerated()), id: \.offset) { _, change in
                    inNotes(change.text, bar: change.firstBar)
                }
            }
            .padding(.leading, nameWidth + CGFloat.ds("s-2"))
        }
    }

    /// A place named in words that selects its bar in the notes.
    private func inNotes(_ words: String, bar number: Int) -> some View {
        Button(words) {
            if let range = map.bar(number) { leave(range, insights: false) }
        }
        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        .accessibilityHint(text["dna.inScore"])
    }

    /// The chords the piece is built on, each heard on its first bar and lit on the harmony lane's chords.
    @ViewBuilder private var chordsPoint: some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            pointName(text["map.chords"])
            if map.mainChords.isEmpty {
                Text(text[map.harmony.isEmpty ? "dna.harmonyEmpty" : "map.chordsUnclear"]).dsType(.body).fixedSize(horizontal: false, vertical: true)
            } else {
                let words = PieceMemo(map: map, text: text).chords
                FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                    ForEach(Array(map.mainChords.enumerated()), id: \.offset) { index, chord in
                        Button(words[index]) { hearChord(chord) }
                            .buttonStyle(DSButtonStyle(kind: litChord == chord.symbol ? .secondary : .quiet, compact: true))
                            .accessibilityLabel(DnaIntro.chordName(chord, text))
                    }
                }
            }
        }
    }

    /// What the opening is made of: the first idea and where it returns, and how much of the piece is new.
    @ViewBuilder private var openingPoint: some View {
        let idea = DnaIntro.mainIdea(map)
        if idea != nil || !map.newMaterial.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.opening"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    if let idea {
                        Text("\(idea.title). \(idea.summary)").dsType(.body).fixedSize(horizontal: false, vertical: true)
                    }
                    if !map.newMaterial.isEmpty {
                        Text(text.format("map.newOf", String(map.newBarCount), String(map.barCount)))
                            .dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                    }
                    if let idea {
                        Button(text["dna.inScore"]) { leave(idea.onset..<idea.end, insights: false) }
                            .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    }
                }
            }
        }
    }

    /// The form in letters, each section into the notes as a tap on the score's letter selects it (plan item 3: «В нотах»
    /// on the form's sections, as the ideas have it).
    private var formPoint: some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            pointName(text["dna.form"])
            FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                ForEach(map.form) { section in
                    Button("\(section.label) · \(bars(section.firstBar, section.lastBar))") {
                        leave(section.selectableOnset..<section.selectableEnd, insights: false)
                    }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .accessibilityHint(text["dna.inScore"])
                }
            }
        }
    }

    /// «Где музыка выдыхает»: the phrases' full and half closes in time order, each into the notes at its bar, and why they
    /// matter in one line.
    @ViewBuilder private var cadencesPoint: some View {
        if !map.cadences.isEmpty {
            let listed = DnaIntro.shown(map.cadences, open: introOpen.contains("map.cadences"))
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.cadences"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                        ForEach(Array(listed.items.enumerated()), id: \.offset) { _, cadence in
                            inNotes("\(bars(cadence.bar, cadence.bar)) · \(cadence.kind(text))", bar: cadence.bar)
                                .accessibilityLabel(cadence.explanation.isEmpty ? cadence.kind(text) : cadence.explanation)
                        }
                        moreButton("map.cadences", listed.more)
                    }
                    caption(text["map.cadencesWhy"])
                }
            }
        }
    }

    /// «Где вершина»: the bars where music-core's measures meet, in its words, into the notes.
    @ViewBuilder private var peakPoint: some View {
        if let peak = map.peak, let range = map.span(peak.firstBar, peak.lastBar) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.peak"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    Text(peak.text).dsType(.body).fixedSize(horizontal: false, vertical: true)
                    Button(text["dna.inScore"]) { leave(range, insights: false) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
        }
    }

    /// «Где рука прыгает»: each place by its hand and bars, into the notes; the place with the most jumps in music-core's
    /// words, and that the hands are the app's guess where they are.
    @ViewBuilder private var leapsPoint: some View {
        if let top = map.leaps.first {
            let listed = DnaIntro.shown(map.leaps, open: introOpen.contains("map.leaps"))
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.leaps"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                        ForEach(Array(listed.items.enumerated()), id: \.offset) { _, leap in
                            Button("\(text[leap.hand == "left" ? "howto.left" : "howto.right"]) · \(bars(leap.firstBar, leap.lastBar))") {
                                if let range = map.span(leap.firstBar, leap.lastBar) { leave(range, insights: false) } // E-map-7
                            }
                            .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                            .accessibilityLabel(leap.text)
                            .accessibilityHint(text["dna.inScore"])
                        }
                        moreButton("map.leaps", listed.more)
                    }
                    caption(DnaIntro.leapsWords(map.leaps, top, text))
                }
            }
        }
    }

    /// «ещё N»: the point's whole list, in place (E-map-5); nothing where none is left out.
    @ViewBuilder private func moreButton(_ point: String, _ more: Int) -> some View {
        if more > 0 {
            Button(text.format("map.more", String(more))) { introOpen.insert(point) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
    }

    private func caption(_ words: String) -> some View {
        Text(words).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
    }

    /// «Сыграть сразу»: the bass, the section's chords, the main motif; «Играть вместе» where the hands can be told apart.
    @ViewBuilder private var playNowBlock: some View {
        let entries = DnaIntro.entries(map)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Text(text["map.playNow"]).overline().accessibilityAddTraits(.isHeader).padding(.top, CGFloat.ds("s-2"))
                let bass = entries.filter { $0.kind == .bass }
                if !bass.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                        Text(text["map.bass"]).dsType(.label)
                        FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                            ForEach(bass) { entry in entryButton(entry) }
                        }
                    }
                }
                ForEach(entries.filter { $0.kind != .bass }) { entry in entryButton(entry) }
                if let section = DnaIntro.chordsUnsure(map), !entries.contains(where: { $0.kind != .motif }) {
                    // Only the motif because music-core read the first section's chords unsure (E-map-1).
                    Text(text.format("map.chordsNotSure", section.label)).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if player.handsHeld.canSeparate, entries.contains(where: { $0.kind != .motif }) { // E-map-2
                    Toggle(text["map.together"], isOn: $together)
                        .dsType(.label)
                        .tint(Color.ds("accent"))
                        .frame(maxWidth: wordsWidth, alignment: .leading)
                }
            }
        }
    }

    private func entryButton(_ entry: DnaIntro.Entry) -> some View {
        Button(DnaIntro.label(entry, map, text, short: entry.kind == .bass)) {
            stop() // E-map-3: the map's sound first
            playNow(entry, DnaIntro.label(entry, map, text, short: false), together && entry.kind != .motif)
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .accessibilityLabel(DnaIntro.label(entry, map, text, short: false))
        .accessibilityHint(text["map.playNowHint"])
    }

    /// A chord of the piece tapped: lit on the harmony lane's chords, and its first bar heard (a second tap opens the score
    /// there, as a mark does; E-map-4).
    private func hearChord(_ chord: DnaMap.MainChord) {
        litChord = chord.symbol
        if let first = chord.bars.first, let range = map.bar(first) { tap(range) }
    }
}

/// The rules of «Знакомство» and «Сыграть сразу», over the map alone (DnaIntroTests).
enum DnaIntro {
    /// The most changes of metre or of tempo the map names, each into the notes; the lanes hold the rest.
    static let mostChanges = 3

    /// An entry of «Сыграть сразу»: a Try chip run over the first section, or the main motif.
    struct Entry: Equatable, Identifiable {
        enum Kind: Equatable {
            case bass, chords, motif
        }

        var kind: Kind
        /// The Try chip music-core runs (`try`); nil for the motif, which plays as written.
        var chip: String?
        /// What is selected and played: the part of the first section a tap selects, or the motif's passage.
        var range: Range<Double>

        var id: String { chip ?? "motif" }
    }

    /// The first section of the form, which «Сыграть сразу» plays over; nil without a form.
    static func firstSection(_ map: DnaMap) -> FormSection? {
        guard let section = map.playNow?.section else { return nil }
        return map.form.first { $0.id == section }
    }

    /// The section whose chords music-core read too unsure to play over (its `harmony.sections[].clear` false), so the
    /// map says so; nil when they are clear, even if no way runs there (E-map-1: the screen states only what music-core says).
    static func chordsUnsure(_ map: DnaMap) -> FormSection? {
        guard let section = firstSection(map),
              map.sectionHarmony.first(where: { $0.id == section.id })?.clear == false else { return nil }
        return section
    }

    /// The idea the map calls the main motif: the first music-core found, never the player's own selection.
    static func mainIdea(_ map: DnaMap) -> DnaMap.Idea? {
        map.ideas.first { !$0.fromSelection }
    }

    /// The entries in the map's order (Andrei 18:29Z: the bass first): the bass chips and the held chord music-core found to
    /// run over the first section, in its order (it lists none where the section's chords are not clear), then the motif.
    static func entries(_ map: DnaMap) -> [Entry] {
        var entries: [Entry] = []
        if let section = firstSection(map) {
            let range = section.selectableOnset..<section.selectableEnd
            for chip in map.playNow?.chips ?? [] {
                switch chip {
                case "v12.roots", "v12.octaves", "v12.fifth": entries.append(Entry(kind: .bass, chip: chip, range: range))
                case "v2.held": entries.append(Entry(kind: .chords, chip: chip, range: range))
                default: continue
                }
            }
        }
        if let idea = mainIdea(map), idea.end > idea.onset {
            entries.append(Entry(kind: .motif, chip: nil, range: idea.onset..<idea.end))
        }
        return entries
    }

    /// The most entries a point of «Знакомство» lists before «ещё N» (the band stays short).
    static let mostShown = 3

    /// The entries a point shows, and how many «ещё N» stands for: all of them once the player opened it (E-map-5).
    static func shown<Item>(_ items: [Item], open: Bool) -> (items: [Item], more: Int) {
        open || items.count <= mostShown ? (items, 0) : (Array(items.prefix(mostShown)), items.count - mostShown)
    }

    /// The line under the jumps: music-core's words for the place with the most, and that the hands are the app's guess where
    /// any place's are (E-map-6; provenance: an inferred hand is never shown as the file's).
    static func leapsWords(_ leaps: [DnaMap.Leap], _ top: DnaMap.Leap, _ text: UIText) -> String {
        leaps.contains(where: \.inferred) ? "\(top.text). \(text["map.handsGuessed"])" : "\(top.text)."
    }

    /// The later stretches of the metre: where it changes, and to what.
    static func meterChanges(_ map: DnaMap) -> [DnaMap.MeterSpan] {
        Array(map.meter.dropFirst())
    }

    /// An entry in words: the bass alone («октавы») beside «Бас:», or whole («Бас: октавы», «Аккорды раздела A»,
    /// «Главный мотив»), which also names the way tried in Insights.
    static func label(_ entry: Entry, _ map: DnaMap, _ text: UIText, short: Bool) -> String {
        let part: String
        switch entry.chip {
        case "v12.roots": part = text["map.bassOne"]
        case "v12.octaves": part = text["map.bassOctaves"]
        case "v12.fifth": part = text["map.bassFifth"]
        case "v2.held": return text.format("map.chordsOf", firstSection(map)?.label ?? "")
        default: return text["map.motif"]
        }
        return short ? part : text.format("map.bassWay", part)
    }

    /// "Am, i, tonic, 27 bars" for VoiceOver.
    static func chordName(_ chord: DnaMap.MainChord, _ text: UIText) -> String {
        "\(DnaMap.chordWords(chord.symbol, chord.degree, chord.function, text)), \(text.count("dna.bars", chord.bars.count))"
    }
}
