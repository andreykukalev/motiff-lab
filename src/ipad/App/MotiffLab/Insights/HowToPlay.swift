import SwiftUI

/// «Как сыграть» (v1.15 plan item 2, v1.16 items 1–3): one lens of the stream, first among its chips, whose rows are built
/// only from what music-core already returns for the selection and the screen's own ways to play it: what each hand plays
/// («Из каких кусков»), where the passage is heard again (less to learn than it seems), the hands with the texture, where
/// the work is («Где трудно»), the fingering, the loop speeding up, Focus with the roll, music-core's «Упростить» first,
/// then as written, and the signs drawn in those bars. No row says anything music-core does not state.
enum HowToPlay {
    /// The lens's id among the stream's (`InsightsController.lenses`, `show(lens:)`).
    static let lens = "howToPlay"
    static let recurrencesFact = "structure.recurrences"
    static let textureFact = "character.texture"
    /// What each hand plays, a place a line (music-core's `HandFigures`, v1.16).
    static let figuresFact = "character.figures"
    /// The selection's places of work, or the line that it has none (music-core's `PieceWork.SelectionFact`, v1.16).
    static let workFact = "character.work"
    /// The signs «Как читать эти знаки» lists before «Ещё N».
    static let signsShown = 6
    /// The Try chip «Упростить» (`TryChips`), offered on a fact where its step runs on the selection.
    static let simplifyChip = "v6.simplify"

    /// What the screen does for a row, built by Workspace, which holds the player and the score; nil where it is not
    /// offered.
    struct Actions {
        /// «Правая», «Левая»: the selection looped in that hand alone (`true` for the right); nil where the hands cannot be
        /// told apart.
        var hear: ((_ right: Bool) -> Void)?
        /// «Аппликатура» for the selection's notes; nil on a guitar version, whose fingers are the guitar's.
        var fingering: (() -> Void)?
        /// The notes are shown as a guitar version: no row about the piano's hands or the piano score's signs (as
        /// `DnaScreen.guitar`).
        var guitar: Bool
        /// The loop speeding up (v1.13's ramp), with its numbers in words.
        var slowly: (words: String, start: () -> Void)?
        /// «Медленно здесь»: a place of «Где трудно» selected and looped speeding up, as the map's «Медленно».
        var slowlyAt: ((Range<Double>) -> Void)?
        /// Focus with the roll: where the notes lie on the keyboard.
        var keyboard: (() -> Void)?
    }

    /// Where music-core hears the selection again in the piece, a place each time; nil where it names none.
    static func recurrences(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == recurrencesFact && !$0.places.isEmpty }
    }

    /// The texture, which says what each hand plays; nil where music-core states none.
    static func texture(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == textureFact }
    }

    /// What each hand plays, a place a line; nil where music-core names no figure.
    static func figures(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == figuresFact && !$0.places.isEmpty }
    }

    /// Where the work is, a place each (at most three), or music-core's line that there is none; nil where it states
    /// neither (a piece with no tempo).
    static func work(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == workFact }
    }

    /// The 1.15 name of «Прыжки», which the UX baseline of 1.15 (INS-02) still asks for; goes with the baseline of 1.16.
    static func leaps(_ understanding: Understanding) -> Fact? { work(understanding) }

    /// «Упростить» as music-core offers it on one of the selection's facts, with that fact; nil where it offers it on none
    /// (its step would not run there).
    static func simpler(_ understanding: Understanding) -> (fact: Fact, way: Fact.Try)? {
        for fact in understanding.facts {
            if let way = fact.tries.first(where: { $0.id == simplifyChip }) { return (fact, way) }
        }
        return nil
    }
}

/// The rows of «Как сыграть», shown while the stream is filtered to it.
struct HowToPlayRows: View {
    @ObservedObject var insights: InsightsController
    let understanding: Understanding
    let text: UIText
    let actions: HowToPlay.Actions
    /// The signs «Ещё N» opened all of: another selection's signs fold them again.
    @State private var signsOpen: [Understanding.Sign] = []

    var body: some View {
        // E-howto-1: a row music-core states nothing for is left out.
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            // What each hand plays and where the work is are the piano's hands, the signs the piano score's: none on a
            // guitar version (E-howto-5).
            if !actions.guitar, let fact = HowToPlay.figures(understanding) {
                row(text["howto.pieces"]) {
                    places(fact, slowly: false)
                    Button(text["circle.show"]) { insights.choose(fact) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
            if let fact = HowToPlay.recurrences(understanding) {
                row(text["howto.less"]) {
                    claim(fact)
                    Button(text["circle.show"]) { insights.choose(fact) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
            hands
            if !actions.guitar, let fact = HowToPlay.work(understanding) {
                row(text["howto.hard"]) {
                    if fact.places.isEmpty { claim(fact) } else { places(fact, slowly: true) } // E-howto-6
                }
            }
            if let fingering = actions.fingering {
                row(text["howto.fingers"]) {
                    Button(text["howto.fingering"], action: fingering).buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                }
            }
            if let slowly = actions.slowly {
                row(text["howto.slowly"]) {
                    Text(slowly.words).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    Button(text["howto.slowlyStart"], action: slowly.start).buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                }
            }
            if let keyboard = actions.keyboard {
                row(text["howto.keyboard"]) {
                    Button(text["howto.focusRoll"], action: keyboard).buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                }
            }
            simpler
            if !actions.guitar, !understanding.signs.isEmpty {
                row(text["howto.signs"]) { signs }
            }
        }
    }

    /// A fact's places, a line each, its bars small after it: a tap rings that place and moves playback there; on «Где
    /// трудно» each has «Показать в нотах» and «Медленно здесь». Under them, where the hands are the app's guess, that it is
    /// (E-howto-8).
    @ViewBuilder private func places(_ fact: Fact, slowly: Bool) -> some View {
        ForEach(Array(fact.places.enumerated()), id: \.offset) { index, place in
            let on = insights.chosen?.fact == fact && insights.chosen?.place == index
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                Button { insights.choosePlace(index, of: fact) } label: {
                    (Text(place.label) + (place.bars.map(DnaIntro.small) ?? Text("")))
                        .dsType(.body).foregroundStyle(Color.ds(on ? "accent-hover" : "ink-2"))
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(text["understand.placeHint"])
                .accessibilityAddTraits(on ? .isSelected : [])
                if slowly, let slowlyAt = actions.slowlyAt {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        Button(text["circle.show"]) { insights.choosePlace(index, of: fact) }
                            .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                        Button { slowlyAt(place.onset..<place.end) } label: {
                            HStack(spacing: CGFloat.ds("s-1")) {
                                Icon(name: "loop", size: CGFloat.ds("icon-s"))
                                Text(text["howto.slowlyHere"])
                            }
                        }
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                        .accessibilityHint(text["howto.slowlyHereHint"])
                    }
                }
            }
        }
        if fact.certainty == "inferred" {
            Text(text["howto.handsGuessed"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
    }

    /// «Как читать эти знаки»: music-core's line for each sign drawn in the selected bars and where, the first
    /// `HowToPlay.signsShown`, then «Ещё N» for the rest, opened in place (E-signs-1).
    @ViewBuilder private var signs: some View {
        let all = understanding.signs
        let open = signsOpen == all
        ForEach(Array(all.prefix(open ? all.count : HowToPlay.signsShown).enumerated()), id: \.offset) { _, sign in
            (Text(sign.text) + DnaIntro.small(sign.place))
                .dsType(.body).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
        }
        if !open, all.count > HowToPlay.signsShown {
            Button(text.format("howto.signsMore", String(all.count - HowToPlay.signsShown))) { signsOpen = all }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
    }

    /// «Руки»: the texture as music-core states it, and each hand alone where they can be told apart.
    @ViewBuilder private var hands: some View {
        let texture = HowToPlay.texture(understanding)
        if texture != nil || actions.hear != nil {
            row(text["howto.hands"]) {
                if let texture { claim(texture) }
                if let hear = actions.hear {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        playButton(text["howto.right"]) { hear(true) }
                        playButton(text["howto.left"]) { hear(false) }
                    }
                }
            }
        }
    }

    /// «Сначала проще»: music-core's «Упростить» tried on the selection (in plum, at the stream's top with Keep and Leave),
    /// then the original as written.
    @ViewBuilder private var simpler: some View {
        if let simpler = HowToPlay.simpler(understanding) {
            row(text["howto.simpler"]) {
                if insights.trial?.way == simpler.way, insights.trial?.factId == simpler.fact.id {
                    Button(text["howto.asWritten"]) { Task { await insights.leave() } }
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                } else {
                    Button(simpler.way.label) { Task { await insights.tryWay(simpler.way, of: simpler.fact) } }
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                        .disabled(insights.starting != nil) // E-howto-2
                }
            }
        }
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(title).dsType(.label).foregroundStyle(Color.ds("ink")).accessibilityAddTraits(.isHeader)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func claim(_ fact: Fact) -> some View {
        Text(fact.claim).dsType(.body).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
    }

    private func playButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(title) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
    }
}
