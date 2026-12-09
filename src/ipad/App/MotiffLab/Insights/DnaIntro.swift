import SwiftUI

/// The map's «Знакомство» and «Сыграть сразу» (v1.15 plan item 4, Andrei 2026-12-07 18:18Z–18:29Z; v1.19 plan item 4): under
/// the harmony scheme, which now says the key, metre, tempo, form and how the harmony moves (`DnaScheme.swift`), the piece
/// understood as a musician starts one: how much work it holds and where (the work strip, `DnaWork.swift`, 19:39Z), two or
/// three things to play at once, the left hand's bass first, and what the opening is made of; where the music closes is
/// under «Другие ряды». A place is said by its role in the form first, its bars after it, small (20:53Z). Only words over
/// music-core's answers (`dna`, `tempo`); what is played is music-core's Try chips and the first idea. Playing it on the
/// notes is the screen's (`playNow`), which closes the map.
extension DnaScreen {
    var intro: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["map.intro"]).overline().accessibilityAddTraits(.isHeader)
            work // on the bar axis, as wide as the lanes
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                playNowBlock
                openingPoint
            }
            .frame(maxWidth: wordsWidth, alignment: .leading)
        }
    }

    /// A point's name, in the column of the lanes' names.
    func pointName(_ name: String) -> some View {
        Text(name).dsType(.label).foregroundStyle(Color.ds("ink-2")).frame(width: nameWidth, alignment: .leading)
    }

    /// A place named in words that selects its bar in the notes.
    private func inNotes(_ words: Text, bar number: Int) -> some View {
        Button {
            if let range = map.bar(number) { leave(range, insights: false) }
        } label: {
            words
        }
        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        .accessibilityHint(text["dna.inScore"])
    }

    /// What the opening is made of: the first idea and where it returns (how much of the piece is new is the work strip's).
    @ViewBuilder private var openingPoint: some View {
        if let idea = DnaIntro.mainIdea(map) {
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.opening"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    DnaIntro.opening(idea, bars: DnaIntro.originalBars(idea).map { bars($0.first, $0.last) })
                        .dsType(.body).fixedSize(horizontal: false, vertical: true)
                    Button(text["dna.inScore"]) { leave(idea.onset..<idea.end, insights: false) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
        }
    }

    /// «Где музыка выдыхает»: the phrases' full and half closes in time order, each into the notes at its bar, and why they
    /// matter in one line.
    @ViewBuilder var cadencesPoint: some View {
        if !map.cadences.isEmpty {
            let listed = DnaIntro.shown(map.cadences, open: introOpen.contains("map.cadences"))
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.cadences"])
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                        ForEach(Array(listed.items.enumerated()), id: \.offset) { _, cadence in
                            inNotes(cadence.title.isEmpty ? Text("\(bars(cadence.bar, cadence.bar)) · \(cadence.kind(text))")
                                : DnaIntro.placed(cadence.title, bars(cadence.bar, cadence.bar)), bar: cadence.bar)
                                .accessibilityLabel(cadence.explanation.isEmpty ? cadence.kind(text) : cadence.explanation)
                        }
                        moreButton("map.cadences", listed.more)
                    }
                    caption(text["map.cadencesWhy"])
                }
            }
        }
    }

    /// «Где меняется» (v1.19, under «Другие ряды» beside the closes; the scheme's line says the changes with «→»): where the
    /// key, the metre or the tempo changes, its bars small after it, each into the notes at its first bar.
    @ViewBuilder var changesPoint: some View {
        let changes = DnaIntro.changes(map, text)
        if !changes.isEmpty {
            let listed = DnaIntro.shown(changes, open: introOpen.contains("map.changes"))
            HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                pointName(text["map.changes"])
                FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .top) {
                    ForEach(Array(listed.items.enumerated()), id: \.offset) { _, change in
                        inNotes(DnaIntro.placed(change.words, bars(change.firstBar, change.lastBar)), bar: change.firstBar)
                    }
                    moreButton("map.changes", listed.more)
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

    func caption(_ words: String) -> some View {
        Text(words).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
    }

    /// «Играть вместе» (v1.15): the app plays the melody while the player plays; as wide as the map's words, its label
    /// wrapping there.
    var togetherSwitch: some View {
        Toggle(text["map.together"], isOn: $together)
            .dsType(.label)
            .tint(Color.ds("accent"))
            .frame(maxWidth: wordsWidth, alignment: .leading)
    }

    /// «Сыграть сразу»: the bass, the section's chords, the main motif; «Играть вместе» where the hands can be told apart
    /// and no scheme shows its switch.
    @ViewBuilder private var playNowBlock: some View {
        let entries = DnaIntro.entries(map)
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Text(text["map.playNow"]).overline().accessibilityAddTraits(.isHeader).padding(.top, CGFloat.ds("s-2"))
                let bass = entries.filter { $0.kind == .bass }
                if !bass.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                        Text(DnaIntro.bassName(map, text)).dsType(.label)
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
                // One «Играть вместе» on the map: beside «Сыграть раздел», which these entries read too; here only where no
                // scheme shows it (E-map-2, E-scheme-8).
                if !schemeShown, player.handsHeld.canSeparate, entries.contains(where: { $0.kind != .motif }) {
                    togetherSwitch
                }
            }
        }
    }

    /// An entry by what it is; the motif's bars after it, small (E-map-13).
    private func entryButton(_ entry: DnaIntro.Entry) -> some View {
        let words = DnaIntro.label(entry, map, text, short: entry.kind == .bass)
        let motifBars = entry.kind == .motif ? DnaIntro.mainIdea(map).flatMap(DnaIntro.originalBars).map { bars($0.first, $0.last) } : nil
        return Button {
            stop() // E-map-3: the map's sound first
            playNow(entry, DnaIntro.label(entry, map, text, short: false), together && entry.kind != .motif)
        } label: {
            if let motifBars { DnaIntro.placed(words, motifBars) } else { Text(words) }
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .accessibilityLabel(DnaIntro.label(entry, map, text, short: false))
        .accessibilityHint(text["map.playNowHint"])
    }
}

/// The rules of «Знакомство» and «Сыграть сразу», over the map alone (DnaIntroTests).
enum DnaIntro {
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

    /// A change of the key, the metre or the tempo: what it changes to, in words, and its bars.
    struct Change: Equatable {
        var words: String
        var firstBar: Int
        var lastBar: Int
    }

    /// Where the key, the metre or the tempo changes, in bar order (the key and the metre first where they change in one
    /// bar): the key lane's and the metre's later stretches that name another, and music-core's tempo changes.
    static func changes(_ map: DnaMap, _ text: UIText) -> [Change] {
        var changes: [Change] = []
        var key = map.keys.first?.name(text)
        for span in map.keys.dropFirst() where span.name(text) != key {
            key = span.name(text)
            changes.append(Change(words: span.name(text), firstBar: span.firstBar, lastBar: span.firstBar))
        }
        var meter = map.meter.first?.signature
        for span in map.meter.dropFirst() where span.signature != meter {
            meter = span.signature
            changes.append(Change(words: text.format("map.meterIs", span.signature), firstBar: span.firstBar, lastBar: span.firstBar))
        }
        for change in map.tempo?.changes ?? [] where !change.text.isEmpty {
            changes.append(Change(words: change.text, firstBar: change.firstBar, lastBar: change.lastBar))
        }
        let ordered = changes.enumerated().sorted { a, b in
            a.element.firstBar == b.element.firstBar ? a.offset < b.offset : a.element.firstBar < b.element.firstBar
        }
        return ordered.map { $0.element }
    }

    /// The entries a point shows, and how many «ещё N» stands for: all of them once the player opened it (E-map-5).
    static func shown<Item>(_ items: [Item], open: Bool) -> (items: [Item], more: Int) {
        open || items.count <= mostShown ? (items, 0) : (Array(items.prefix(mostShown)), items.count - mostShown)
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

    /// «Бас раздела A:», the bass ways' row named by the section they run over (Andrei 2026-12-07 20:53Z: a place by its role).
    static func bassName(_ map: DnaMap, _ text: UIText) -> String {
        text.format("map.bass", firstSection(map)?.label ?? "")
    }

    /// The bars an idea is first heard in, music-core's "original" mark; nil where none is marked.
    static func originalBars(_ idea: DnaMap.Idea) -> (first: Int, last: Int)? {
        idea.marks.first { $0.kind == "original" }.map { ($0.firstBar, $0.lastBar) }
    }

    /// A place in words, its role first and its bars after it, small (v1.15; Andrei 2026-12-07 20:53Z: bare bars do not stick).
    static func placed(_ role: String, _ bars: String) -> Text {
        Text(role) + small(bars)
    }

    /// «Тема. Первые две фразы … · такты 0–7»: the opening's idea by what it is, then why, its bars small; its title where
    /// music-core names it only by number.
    static func opening(_ idea: DnaMap.Idea, bars: String?) -> Text {
        let said = idea.name.isEmpty ? Text("\(idea.title). \(idea.summary)") : Text(idea.name).fontWeight(.semibold) + Text(". \(idea.summary)")
        guard let bars, !idea.name.isEmpty else { return said }
        return said + small(bars)
    }

    /// « · такты 31–37» in the caption's size and the second ink.
    static func small(_ bars: String) -> Text {
        Text(" · " + bars).font(DSType.caption.token.font).foregroundStyle(Color.ds("ink-2"))
    }
}
