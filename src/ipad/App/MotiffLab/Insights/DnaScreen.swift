import SwiftUI

/// Piece DNA (0018 section 11; testing item 22; the web app's PieceDnaMap): the third place, a full-screen map of the
/// whole piece read top to bottom: first the harmony scheme of a stretch of the form (v1.19, `DnaScheme.swift`), then
/// «Знакомство» (where the work is, what to play at once, the opening), then «Другие ряды», closed until asked (v1.19 plan
/// answer 2): the summary, the closes, the lanes (the form with arcs between sections that share material, the key, the
/// harmony with the closes as dots, the density, new material, register and dynamics folded, a lane per idea with a mark
/// at every place it is heard) and a card per idea. A mark plays its passage; a second tap opens the score there. Ask
/// about the piece opens the assistant's popover at the button, over the map, which stays as it was. The map explains
/// itself (testing item 30): a line on what it shows, a line under each lane's name, the form coloured by letter, the
/// harmony in rows that turn on and off (chords, steps of the key, functions in their own colours), the closes in words
/// that say what they are when tapped, and the circle of fifths of a section from the key and harmony lanes.
struct DnaScreen: View {
    let map: DnaMap
    let title: String
    @ObservedObject var player: Player
    let text: UIText
    /// Back to the notes (the map left More in v1.15, so it has no ‹ More).
    let close: () -> Void
    /// Leaves for the score with the passage selected, and Insights open on it when asked.
    let showInScore: (Range<Double>, Bool) -> Void
    /// Add Structure bookmarks: answers how many were added (DnaBookmarks says it in words), nil when nothing could be.
    let addBookmarks: () async -> Int?
    /// Ask about the piece: the map closes for the score, with the assistant beside it on the whole piece.
    let ask: () -> Void
    /// While the notes show in another key (v1.10), the line that the map is the written key's, as Insights says it
    /// (`KeyViewModel.factsNote`, spec «Другая тональность» 4, E-key-16); nil as written.
    let keyNote: String?
    /// «Сыграть сразу» (v1.15): the map closes for the notes with the entry's passage selected and played there; the entry's
    /// words name the way tried, and «Играть вместе» says whether the app plays the melody while the player plays it.
    let playNow: (_ entry: DnaIntro.Entry, _ words: String, _ together: Bool) -> Void
    /// «Медленно» on a place of work (v1.15): the map closes for the notes with the bars selected, looped speeding up (v1.13's ramp).
    let slowly: (Range<Double>) -> Void
    /// The notes are shown as a guitar version: the work strip leaves out its places, which are the piano's hands (E-map-11).
    let guitar: Bool
    /// The Reference's views the scheme's cards draw with (v1.19), handed in by Workspace; none in a test.
    var art = SchemeArt.none
    /// The app's one chord card (`ChordGlance`), which a chord chosen on the scheme shows, as the Assistant's links do;
    /// given by Workspace, none in a test (the chord's own words then).
    @Environment(\.chordCard) var sharedChordCard

    // The view's own state, not private: its extensions in the other Dna*.swift files read and write it.
    @State var heard: Range<Double>? = nil
    @State var playing = false
    /// The passage a card's Hear plays once: that button reads Stop while it sounds, in place (#582 item 14).
    @State var cardHeard: Range<Double>? = nil
    @State var moreLanes = false
    @State var status: String? = nil
    @ObservedObject var settings = DeviceSettings.shared
    /// The circle of fifths open over the map, and the chord picked on it by number.
    @State var circle: DnaMap.SectionCircle? = nil
    @State var chosenChord: Int? = nil
    /// What a tapped close says, and its bar.
    @State var explained: String? = nil
    @State var explainedRange: Range<Double>? = nil
    /// «Играть вместе» (v1.15): the app plays the section's melody, the right hand, while the player plays the entry.
    @State var together = false
    /// The stretch of the form whose scheme shows, by id; nil for the first with one (`HarmonyScheme.stretch`).
    @State var stretchId: String? = nil
    /// What is chosen on the scheme, its card shown; nil for the stretch's first move (`HarmonyScheme.choice`).
    @State var chosen: SchemeChoice? = nil
    /// What the card shows on the keys: the step of the chosen move, or the form of the chosen chord.
    @State var cardStep = 0
    /// «Другие ряды» opened or closed by the player; nil until then: closed under a scheme, open where none shows (E-scheme-1).
    @State var otherRows: Bool? = nil
    /// Puts the player's hands back as they were before «Сыграть раздел» with «Играть вместе» (`handsGivenBack`).
    @State var handsBack: (@MainActor () -> Void)? = nil
    /// The screen is wider than it is tall: the scheme and its card side by side.
    @State var landscape = false
    /// The points of «Знакомство» whose list the player opened past its first three («ещё N»), by the point's word key.
    @State var introOpen: Set<String> = []

    /// The lane names' column, as the web app's `--name`.
    let nameWidth: CGFloat = 176
    /// The widest the map's own words run: the summary, what an action did.
    let wordsWidth: CGFloat = 640

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-5")) {
                if let keyNote {
                    Text(keyNote).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: wordsWidth, alignment: .leading)
                }
                if let status { // what the header's last action did, at the top of the map, under the header
                    Text(status).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: wordsWidth, alignment: .leading)
                }
                scheme
                intro
                otherRowsBlock
            }
            .padding(.horizontal, CGFloat.ds("s-4"))
            .padding(.top, CGFloat.ds("h-touch") + CGFloat.ds("s-5"))
            .padding(.bottom, CGFloat.ds("s-8"))
        }
        .overlay(alignment: .top) { bar }
        .overlay(alignment: .bottomTrailing) {
            pop.padding(CGFloat.ds("s-4"))
        }
        .background(Color.ds("desk").ignoresSafeArea())
        .background(GeometryReader { proxy in
            Color.clear
                .onAppear { landscape = proxy.size.width > proxy.size.height }
                .onChange(of: proxy.size) { _, size in landscape = size.width > size.height }
        })
        .onChange(of: player.state == .stopped) { _, stopped in
            if stopped { handsGivenBack() }
        }
        .onDisappear { stop() }
    }

    /// The harmony scheme shows atop the map (E-scheme-1).
    var schemeShown: Bool {
        HarmonyScheme.stretch(map.harmonyMap, chosen: nil) != nil
    }

    /// Whether «Другие ряды» is open: as the player left it, else closed under a scheme and open where none shows.
    private var otherRowsOpen: Bool {
        otherRows ?? !schemeShown
    }

    /// «Другие ряды» (v1.19 plan answer 2): what the map showed first before the scheme, under one button: the summary with
    /// the closes and where the key, metre or tempo changes, the lanes and the ideas' cards.
    @ViewBuilder private var otherRowsBlock: some View {
        let open = otherRowsOpen
        Button {
            otherRows = !open
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Text(open ? "▾" : "▸")
                Text(text["scheme.otherRows"])
            }
        }
        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        .accessibilityValue(text[open ? "scheme.open" : "scheme.closed"])
        if open {
            if !map.summary.isEmpty {
                Text(map.summary)
                    .dsType(.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: wordsWidth, alignment: .leading)
            }
            cadencesPoint.frame(maxWidth: wordsWidth, alignment: .leading)
            changesPoint.frame(maxWidth: wordsWidth, alignment: .leading)
            lanes
            if !map.ideas.isEmpty {
                cards
            }
        }
    }

    /// The header, as the score's bar (Andrei, v0.8 finding 14): Back and the title at the left, the counts, then the map's
    /// own actions at the right by their icons, their words for VoiceOver and the pointer: Play or Stop from the playhead,
    /// Add Structure bookmarks, Ask about the piece. The counts give way first where the bar is short.
    private var bar: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Button {
                stop()
                close()
            } label: {
                Icon(name: "back", size: CGFloat.ds("icon-l"))
                    .frame(minWidth: 40, minHeight: 40)
            }
            .buttonStyle(BarActionStyle())
            .accessibilityLabel(text["dna.back"])
            // The title as the score's bar shows it, in its face, size and place (Andrei, v0.8 finding 11).
            Text(title).barTitle().padding(.horizontal, CGFloat.ds("s-2"))
            Text(text["dna.title"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Spacer(minLength: CGFloat.ds("s-2"))
                    Text(counts).dsType(.label).foregroundStyle(Color.ds("ink-2")).lineLimit(1).fixedSize()
                    barActions
                }
                HStack(spacing: CGFloat.ds("s-2")) {
                    Spacer(minLength: CGFloat.ds("s-2"))
                    barActions
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, CGFloat.ds("s-2"))
        .frame(height: CGFloat.ds("h-touch"))
        .modifier(FloatingSurface())
        .padding(.horizontal, CGFloat.ds("s-4"))
        .padding(.top, CGFloat.ds("s-3"))
    }

    @ViewBuilder private var barActions: some View {
        let stops = DnaPlaying.map(playing: playing, card: cardHeard, state: player.state)
        barButton(stops ? "pause" : "play", text[stops ? "dna.stop" : "dna.play"], action: playFromPlayhead)
        if !map.form.isEmpty {
            barButton("bookmark", text["dna.addBookmarks"]) {
                Task { status = DnaBookmarks.said(added: await addBookmarks(), text) }
            }
        }
        barButton("note", text["ask.aboutPiece"]) {
            stop()
            ask()
        }
    }

    /// An action of the header by its icon, as the score's bar has them.
    private func barButton(_ icon: String, _ words: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Icon(name: icon, size: CGFloat.ds("icon-l")).frame(width: CGFloat.ds("h-control"), height: CGFloat.ds("h-control"))
        }
        .buttonStyle(BarActionStyle())
        .accessibilityLabel(words)
        .help(words)
    }

    /// "106 bars · 4 ideas · A minor".
    private var counts: String {
        var parts = [text.count("dna.bars", map.barCount)]
        if !map.ideas.isEmpty { parts.append(text.count("dna.ideas", map.ideas.count)) }
        if let key = map.keys.first { parts.append(key.name(text)) }
        return parts.joined(separator: " · ")
    }
}
