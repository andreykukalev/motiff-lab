import SwiftUI

/// «Как сыграть» (v1.15 plan item 2): one lens of the stream, first among its chips, whose rows are built only from what
/// music-core already returns for the selection and the screen's own ways to play it: where the passage is heard again
/// (less to learn than it seems), the hands with the texture, where a hand jumps, the fingering, the loop speeding up, Focus with the roll,
/// and music-core's «Упростить» first, then as written. No row says anything music-core does not state.
enum HowToPlay {
    /// The lens's id among the stream's (`InsightsController.lenses`, `show(lens:)`).
    static let lens = "howToPlay"
    static let recurrencesFact = "structure.recurrences"
    static let textureFact = "character.texture"
    /// Where a hand jumps in the selection (music-core's `HandLeaps`, v1.15).
    static let leapsFact = "character.leaps"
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
        /// The notes are shown as a guitar version: no row about the piano's hands jumping (as `DnaScreen.guitar`).
        var guitar: Bool
        /// The loop speeding up (v1.13's ramp), with its numbers in words.
        var slowly: (words: String, start: () -> Void)?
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

    /// Where a hand jumps an octave or more within a beat, a place each time; nil where music-core names none.
    static func leaps(_ understanding: Understanding) -> Fact? {
        understanding.facts.first { $0.id == leapsFact && !$0.places.isEmpty }
    }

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

    var body: some View {
        // E-howto-1: a row music-core states nothing for is left out.
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            if let fact = HowToPlay.recurrences(understanding) {
                row(text["howto.less"]) {
                    claim(fact)
                    Button(text["circle.show"]) { insights.choose(fact) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
            hands
            // The hands' jumps are the piano's, as the fingering is: no row on a guitar version.
            if !actions.guitar, let fact = HowToPlay.leaps(understanding) {
                row(text["howto.leaps"]) {
                    claim(fact)
                    Button(text["circle.show"]) { insights.choose(fact) }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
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
