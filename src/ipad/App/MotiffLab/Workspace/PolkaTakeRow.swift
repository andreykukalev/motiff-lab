import SwiftUI

/// The takes of a card, the newest first: pale and not to be heard while another is on.
struct PolkaTakeRows: View {
    @ObservedObject var takes: PolkaTakes
    let listed: [Take]
    /// What each is captioned with where it is not the chosen place's own: on the screen and for VoiceOver.
    let stretch: (Take) -> (shown: String, spoken: String)?
    /// Over notes a take of theirs can be compared with their sound.
    let compares: Bool
    let text: UIText

    var body: some View {
        ForEach(listed) { take in
            PolkaTakeRow(take: take, words: .init(take, stretch: stretch(take), text), wave: takes.list.waves[take.id], playing: takes.playing == take.id,
                         waits: takes.busy(text), text: text,
                         play: { takes.play(take) }, compare: compares && take.page == nil ? { takes.compare(take) } : nil, remove: { takes.remove(take) },
                         hearClick: { takes.hearClick($0, of: take) })
                .task(id: take.id) { await takes.list.readWave(of: take) }
        }
        .opacity(takes.run.stage == .none ? 1 : PolkaTakeMeasure.earlier)
    }
}

/// A take's row (canvas TL-02, O-03): Play in a ring of 44, «Дубль 3» over the day and how long it is (and «с метрономом» for a take
/// recorded with it, B-48), its wave, and «Ещё». A take that is not the chosen place's says its own stretch after its
/// length («сегодня, 0:06 · 5–6»). More lines make the row higher.
struct PolkaTakeRow: View {
    /// What a row says of its take.
    struct Words {
        let name: String
        let detail: String
        /// The detail for VoiceOver.
        let spoken: String
    }

    let take: Take
    let words: Words
    let wave: RecordingWave?
    let playing: Bool
    /// Why the take cannot be heard now (a take is being recorded).
    let waits: String?
    let text: UIText
    let play: () -> Void
    /// nil where there are no notes to compare it with.
    let compare: (() -> Void)?
    /// What the comparing is called where it is not with the notes.
    var compareTitle: String?
    let remove: () -> Void
    /// «Слышать щелчок» turned on or off, for a take recorded with the metronome.
    let hearClick: (Bool) -> Void
    @State private var moreOpen = false

    var body: some View {
        let name = words.name
        let said = text.format(playing ? "polkaPiece.takes.pause" : "polkaPiece.takes.listen", name)
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.hair)
            HStack(spacing: PolkaSpace.md) {
                Button(action: play) {
                    PolkaIcon(playing ? .pause : .play, size: PolkaMeasure.iconLarge)
                        .foregroundStyle(PolkaColor.ink)
                        .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                        .overlay { Circle().strokeBorder(PolkaColor.ink, lineWidth: 2) }
                        .contentShape(Circle())
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
                .polkaUnavailable(waits)
                .accessibilityLabel(said)
                .accessibilityValue(words.spoken)
                .help(said)
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    Text(words.detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: PolkaTakeMeasure.nameColumn, alignment: .leading)
                .accessibilityHidden(true)
                Spacer(minLength: 0)
                if let wave {
                    PolkaRecordingBarsShape(heights: wave.columns(Int(PolkaTakeMeasure.waveWidth / PolkaMeasure.waveBarStep)), look: Self.look)
                        .fill(PolkaColor.ink)
                        .frame(width: PolkaTakeMeasure.waveWidth, height: PolkaTakeMeasure.waveHeight)
                        .accessibilityHidden(true)
                }
                more(name)
            }
            .padding(.leading, PolkaSpace.md)
            .padding(.trailing, PolkaSpace.xs)
            .padding(.vertical, PolkaSpace.sm)
            .frame(minHeight: PolkaTakeMeasure.row)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-take")
    }

    /// The wave of a take's row: 34 high, the recording wave's bars.
    private static let look = PolkaRecordingRow.Look(height: PolkaTakeMeasure.waveHeight, barStep: PolkaMeasure.waveBarStep,
                                                     barWidth: PolkaMeasure.waveBarWidth)

    /// «Ещё о дубле»: compare with the notes' sound, «Слышать щелчок» for a take recorded with the metronome, delete.
    private func more(_ take: String) -> some View {
        let name = text.format("polkaPiece.takes.more", take)
        return Button { moreOpen = true } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaSize.control, height: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel(name)
        .help(name)
        .polkaPopover(isPresented: $moreOpen) {
            VStack(alignment: .leading, spacing: 0) {
                if let compare {
                    PolkaMoreItem(title: compareTitle ?? text["polkaPiece.takes.compare"], sign: .icon(.swap), close: { moreOpen = false }, action: compare)
                        .polkaUnavailable(waits)
                    PolkaRule(colour: PolkaColor.hair)
                }
                if let click = self.take.click {
                    clickRow(click)
                    PolkaRule(colour: PolkaColor.hair)
                }
                PolkaMoreItem(title: text["polkaPiece.takes.delete"], sign: .icon(.trash), close: { moreOpen = false }, action: remove)
            }
            .frame(width: PolkaSize.panelWidth - PolkaSpace.xxl * 2)
        }
    }

    /// «Слышать щелчок» (brief 4.9.6; B-48; the plan's question 2): a switch, only for a take recorded with the
    /// metronome; the menu stays open, so the switch is seen to turn.
    private func clickRow(_ click: TakeClick) -> some View {
        let title = text["polkaPiece.takes.click"]
        return HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.metro, size: PolkaMeasure.moreIcon).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
                .background(PolkaColor.surface3, in: Circle())
                .accessibilityHidden(true)
            Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).multilineTextAlignment(.leading)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: Binding(get: { click.heard }, set: hearClick), name: title, hint: nil)
                .fixedSize()
                .polkaSwitchFrame()
        }
        .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        .padding(.horizontal, PolkaSpace.sm)
        .accessibilityIdentifier("ml-take-click")
    }
}

extension PolkaTakeRow.Words {
    /// «Дубль 3» with the day, its length, and its `stretch` where it is not the chosen place's.
    init(_ take: Take, stretch: (shown: String, spoken: String)?, _ text: UIText) {
        name = PolkaTakes.name(take, text)
        detail = PolkaTakes.told(take, stretch: stretch?.shown, text)
        spoken = PolkaTakes.told(take, stretch: stretch?.spoken, text)
    }
}
