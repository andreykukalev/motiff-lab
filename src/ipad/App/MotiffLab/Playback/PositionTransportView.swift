import SwiftUI

/// The pill's transport under the playback model (v0.5.2, #495 UX-10, PlaybackModel): one Play button whose look follows
/// the place, cobalt while it plays inside the selection (or, stopped, where Play will play the selection) and ink once
/// playback goes on through the piece, with the place in words alone («такт 10, доля 3», v1.11 plan item 3; #511 section
/// 8.2: no words that come and go, at a width that does not change; VoiceOver still hears play or pause); with a selection,
/// Цикл as its icon and its bars («такты 9–12», finding 22: the word is VoiceOver's and the pointer's tip; `CycleControl`,
/// held for «Постепенно ускорять» since v1.13): turned on, the position goes to the selection's start and the selection repeats. Space is the Play button. The model decides; this only shows it and sends
/// the presses to the player.
struct PositionTransport: View {
    @ObservedObject var player: Player
    /// Expand's passage (v0.6.4, spec 8), nil out of Expand: the model over the passage as a selection that always loops
    /// (ExpandRules.held), so Play plays it round from the playhead inside it and there is no Цикл to turn off (#533 2).
    var passage: Range<Double>?
    let text: UIText
    /// Where the shelf has no room for anything else (E-shelf-6): the place as its bar alone, Цикл as its icon alone; both
    /// keep their whole words for VoiceOver and the large content viewer.
    var short = false

    var body: some View {
        let view = PlaybackModel.view(of: PlaybackScope.shown(player.model, passage: passage))
        HStack(spacing: CGFloat.ds("s-1")) {
            play(view)
            if passage == nil, let selection = player.selection, let bars = player.barBeats.bars(selection, text) {
                Rectangle().fill(Color.ds("hairline")).frame(width: 1, height: 22).padding(.horizontal, 2)
                CycleControl(player: player, tempo: player.tempo, bars: bars, text: text, short: short)
            }
        }
    }

    /// The one Play: a cobalt disc in the selection's context, an ink one in the piece's (02-design-system: cobalt is the
    /// selection, ink the piece), its words in the same colour.
    private func play(_ view: PlaybackModel.View) -> some View {
        let cobalt = view.context == .selection
        let at = player.barBeats.at(view.at)
        let place = at?.words(text) ?? ""
        return Button {
            if let passage { player.playPassage(passage) } else { player.apply(.press) }
        } label: {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: view.playing ? "pause" : "playf", size: CGFloat.ds("icon-s"))
                    .foregroundStyle(Color.ds(cobalt ? "on-accent" : "surface"))
                    .frame(width: CGFloat.ds("h-control"), height: CGFloat.ds("h-control"))
                    .background(Color.ds(cobalt ? "accent" : "ink"), in: Circle())
                // The widest place this piece has holds the width, so the shelf never changes size as the place moves.
                ZStack(alignment: .leading) {
                    ForEach(player.barBeats.widest(text, short: short), id: \.self) { Text($0).monospacedDigit().hidden() }
                    Text((short ? at?.barWords(text) : place) ?? "").monospacedDigit().foregroundStyle(Color.ds(cobalt ? "accent" : "ink"))
                }
                // The kit's heading type, semibold as the place was, so it reads at the instrument (v1.11 plan item 3).
                .dsType(.heading)
                .lineLimit(1)
                .padding(.trailing, CGFloat.ds("s-2"))
            }
            .animation(.ds("t-fast"), value: cobalt)
            // A fingertip's height to touch, the disc as it is (spec score-reading §3.2: targets of at least 44 pt).
            .frame(minHeight: CGFloat.ds("h-touch"))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(.space, modifiers: [])
        .accessibilityLabel(view.playing ? text.format("pill.pauseAt", place) : text.format("pill.play", place))
        .accessibilityHint(text[cobalt ? "pill.playSelectionHint" : "pill.playPieceHint"])
        // At the accessibility text sizes the shelf's type stops growing (`Pill`, E-shelf-6): a long press shows it large.
        .accessibilityShowsLargeContentViewer()
    }
}
