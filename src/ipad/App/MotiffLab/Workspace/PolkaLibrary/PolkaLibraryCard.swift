import SwiftUI

/// How a card lays out (kit rules, «Библиотека: карточка пьесы», «Ширины» and «Вид «Подробно / Кратко»»): whole with
/// «Ваше место» in its column at the right (L2-01, L2-02), whole with «Ваше место» on a line under the tags in a library
/// narrower than 640 (L2-04), or one row of 64 with the title and the composer on one line («Кратко», L2-06).
enum PolkaLibraryCardLayout: Equatable {
    case wide, narrow, brief
}

/// A piece in the library (kit rules, «Библиотека: карточка пьесы», 17.12; canvas L2-01…L2-06): a white card on `ground`.
/// Its title in `card-title` (two lines at most; the words searched for marked on `band`, B-59), its composer in
/// `card-composer` and the key and meter muted («≈ ре минор» where the app assumed the key), what the piece has as an icon
/// and a word and its tags in italic `brass-text` (words, not buttons), and «Ваше место», where it opens, beyond a `line`
/// rule. A recent piece (B-12) says its tempo and how it was played too. Its facts (`PolkaLibraryFacts`) are asked for as
/// the card comes into view. A tap opens the piece where it was left; while pieces are chosen («Выбрать») a circle leads
/// it, a tap ticks it and «⋯» is hidden; else «⋯» beside the card's button offers `more` (details, playlist, tag,
/// delete). Nothing here reads its own geometry: 201 of them scroll within the budget (docs/performance.md).
struct PolkaLibraryCard: View {
    let entry: LibraryEntry
    let layout: PolkaLibraryCardLayout
    var recent = false
    /// The words searched for, marked in the title and the composer.
    var marked: [String] = []
    /// Ticked or not while pieces are chosen; nil otherwise.
    var choice: Bool?
    let text: UIText
    let open: () -> Void
    /// What «⋯» offers, in the kit's order.
    let more: [PolkaAction]
    @EnvironmentObject private var facts: PolkaLibraryFacts

    private var card: PolkaPieceCard? { facts.cards[entry.url] }
    private var place: PolkaLibraryFactsWords.Place { PolkaLibraryFactsWords.place(card, entry: entry, text: text) }
    private var composer: String { entry.composer ?? text["polkaLibrary.noComposer"] }

    var body: some View {
        PolkaLibraryCardFrame(chosen: choice, sideOnTop: layout == .narrow, spoken: text.format("polkaLibrary.row.spoken", entry.title, composer),
                              described: spoken, open: open) {
            switch layout {
            case .wide:
                HStack(spacing: PolkaMeasure.cardInset) {
                    whole
                    PolkaLibraryPlaceColumn(place: place, text: text)
                }
            case .narrow:
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    whole
                    PolkaLibraryPlaceLine(place: place, text: text)
                }
            case .brief:
                brief
            }
        } side: {
            if choice == nil && !more.isEmpty { // E-polka-library-6
                PolkaLibraryMoreButton(title: entry.title, actions: more, text: text)
            }
        }
        .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
    }

    /// The title, the composer's line and what the piece has.
    private var whole: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(PolkaLibraryMarked.attributed(entry.title, marked))
                .polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink).lineLimit(2)
            composerLine.lineLimit(2)
            PolkaLibraryHas(sources: entry.sources, tags: entry.tags, text: text)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// «Кратко»: the title and the composer on one line, «Ваше место» at the end (L2-06).
    private var brief: some View {
        HStack(spacing: PolkaMeasure.cardInset) {
            (Text(PolkaLibraryMarked.attributed(entry.title, marked)).font(PolkaType.cardTitle.font).foregroundStyle(PolkaColor.ink)
                + Text(verbatim: PolkaLibraryFactsWords.separator).font(PolkaType.caption.font).foregroundStyle(PolkaColor.textMuted)
                + composerText)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            PolkaLibraryPlaceLine(place: place, text: text).fixedSize()
        }
        .frame(minHeight: PolkaMeasure.cardShortRow - PolkaMeasure.cardInset * 2)
    }

    private var composerText: Text {
        guard let name = entry.composer else {
            return Text(text["polkaLibrary.noComposer"]).font(PolkaType.caption.font).foregroundStyle(PolkaColor.textMuted)
        }
        return Text(PolkaLibraryMarked.attributed(name, marked)).font(PolkaType.cardComposer.font).foregroundStyle(PolkaColor.text2)
    }

    /// The composer, then the key and meter (or «нот пока нет»), for a recent piece its tempo and how it was played
    /// («♩ = 72 · 70 % · повтор», B-12, Andrei's answer 6 of 17.12), the mark written as on the piece's top line.
    private var composerLine: Text {
        var muted: [String] = []
        if !entry.sources.contains(.notes) {
            muted.append(text["polkaLibrary.noNotesYet"])
        } else if let line = PolkaLibraryFactsWords.line(card) {
            muted.append(line)
        }
        var line = composerText
        if !muted.isEmpty { line = line + mutedText(PolkaLibraryFactsWords.separator + muted.joined(separator: PolkaLibraryFactsWords.separator)) }
        guard recent else { return line }
        if let bpm = card?.tempo {
            let mark = PolkaTempoMark.line(TempoReading.mark(CountedNote.quarter.sign, String(bpm)), PolkaType.caption)
            line = line + mutedText(PolkaLibraryFactsWords.separator)
                + Text(mark).font(PolkaType.caption.font).foregroundStyle(PolkaColor.textMuted)
        }
        let played = PolkaLibraryFactsWords.played(card?.stopped, text: text)
        if !played.isEmpty { line = line + mutedText(PolkaLibraryFactsWords.separator + played.joined(separator: PolkaLibraryFactsWords.separator)) }
        return line
    }

    private func mutedText(_ words: String) -> Text {
        Text(verbatim: words).font(PolkaType.caption.font).foregroundStyle(PolkaColor.textMuted)
    }

    /// The card's description for VoiceOver (kit rules, «Доступность»): the key and meter, what the piece has, its tags,
    /// «Ваше место».
    private var spoken: String {
        [PolkaLibraryFactsWords.spokenKey(entry: entry, card: card, text: text),
         LibrarySource.cardWords(entry.sources, text),
         entry.tags.isEmpty ? "" : text.format("polkaLibrary.card.tags.spoken", entry.tags.joined(separator: ", ")),
         PolkaLibraryPlaceLine.spoken(place, text: text)]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// A card's frame (kit rules): white without a border on `ground`, corners `radius.lg`, inside 14×16; a 2 pt
/// `control-border` frame while its button is pressed (no shift), and while pieces are chosen a circle at its start, the
/// ticked one on `surface-selected` in an `ink` frame of 2. The card's button holds `content`; `side` («⋯», «Добавить»)
/// stands beside it, a button of its own, so VoiceOver reads the card as a group of the two (kit rules, «Доступность»).
struct PolkaLibraryCardFrame<Content: View, Side: View>: View {
    var chosen: Bool?
    /// The side at the card's top (the narrow card, L2-04) rather than its middle.
    var sideOnTop = false
    /// The button's name for VoiceOver («Название, композитор») and its description.
    let spoken: String
    var described = ""
    var hint = ""
    let open: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let side: () -> Side
    @State private var pressed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        let ticked = chosen == true
        HStack(alignment: sideOnTop ? .top : .center, spacing: 0) {
            ProbeButton(action: open) {
                HStack(spacing: PolkaMeasure.cardInset) {
                    if let chosen { PolkaLibraryCheck(on: chosen) }
                    // As high as its words are: offered less, a stack cuts the second line of the first of them.
                    content().fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, PolkaMeasure.cardInset)
                .padding(.leading, PolkaSpace.lg)
                .padding(.trailing, PolkaSpace.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PolkaLibraryCardPress(pressed: $pressed))
            .accessibilityLabel(spoken)
            .accessibilityValue(described)
            .accessibilityHint(hint)
            .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
            side()
                .padding(.top, sideOnTop ? PolkaSpace.xs : 0)
                .padding(.trailing, PolkaSpace.xs)
        }
        .background(ticked ? PolkaColor.surfaceSelected : PolkaColor.paper, in: shape)
        .overlay {
            shape.strokeBorder(ticked ? PolkaColor.ink : pressed ? PolkaColor.controlBorder : Color.clear,
                               lineWidth: PolkaMeasure.selectedBorder)
        }
        .accessibilityElement(children: .contain)
    }
}

/// The card's button: its press drawn by the frame round the whole card (`pressed`), its focus ring.
struct PolkaLibraryCardPress: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            configuration.label
                .foregroundStyle(PolkaColor.ink)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.lg)
        }
        .onChange(of: configuration.isPressed) { _, now in pressed = now }
    }
}

/// The circle at a card's start while pieces are chosen: `control-border` round `paper`, ticked `ink` with a white tick.
struct PolkaLibraryCheck: View {
    let on: Bool

    var body: some View {
        ZStack {
            Circle().fill(on ? PolkaColor.ink : PolkaColor.paper)
            Circle().strokeBorder(on ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: PolkaMeasure.selectedBorder)
            if on { PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.paper) }
        }
        .frame(width: PolkaMeasure.cardCheck, height: PolkaMeasure.cardCheck)
        .accessibilityHidden(true)
    }
}

/// «⋯» beside a card (kit rules, «Справа»): 44×44, named «„Название“: сведения, плейлист, тег, удалить» (`name`); its
/// rows close it and open what they name, as «Ещё» does on the piece screen (B-102).
struct PolkaLibraryMoreButton: View {
    let title: String
    let actions: [PolkaAction]
    let text: UIText

    /// Its VoiceOver name, which says «плейлист» only where its menu offers «Добавить в плейлист» (the playlists can
    /// change, `PolkaLibraryScreen.more`).
    static func name(_ title: String, actions: [PolkaAction], text: UIText) -> String {
        let playlist = actions.contains { $0.title == text["polkaLibrary.choose.playlist"] }
        return text.format(playlist ? "polkaLibrary.card.more" : "polkaLibrary.card.moreNoPlaylist", title)
    }

    var body: some View {
        PolkaMoreButton(name: Self.name(title, actions: actions, text: text)) { close in
            PolkaLibraryMoreItems(actions: actions, close: close)
        }
    }
}

/// What a «⋯» of the library holds, a card's or an observation's: its actions, one under the other.
struct PolkaLibraryMoreItems: View {
    let actions: [PolkaAction]
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(actions.enumerated()), id: \.offset) { at, action in
                if at > 0 { PolkaRule() }
                PolkaMoreItem(title: action.title, close: close, action: action.perform)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// What a piece has (kit rules, «Порядок строк» 3): each material as its icon and word in `text-2`, then its tags in
/// italic `brass-text` with the tag's icon, wrapping; words about the piece, not controls (VoiceOver hears them in the
/// card's description).
struct PolkaLibraryHas: View {
    let sources: [LibrarySource]
    let tags: [String]
    let text: UIText

    var body: some View {
        PolkaFlow(spacing: PolkaSpace.md, lineSpacing: PolkaSpace.xs) {
            ForEach(LibrarySource.onCard(sources), id: \.self) { source in
                if let icon = source.polkaIcon, let words = source.polkaWords {
                    word(icon, text[words]).foregroundStyle(PolkaColor.text2)
                }
            }
            ForEach(tags, id: \.self) { tag in
                word(.tag, tag).italic().foregroundStyle(PolkaColor.brassText)
            }
        }
        .accessibilityHidden(true)
    }

    private func word(_ icon: PolkaIconName, _ words: String) -> some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaIcon(icon, size: PolkaMeasure.cardMaterialIcon)
            Text(words).polkaText(PolkaType.caption).lineLimit(1)
        }
    }
}

/// «Ваше место» in its column at the card's right (L2-01, L2-05): 132 wide beyond a `line` rule, «Ваше место» muted over
/// the place in `label` with even digits (an own phrase's name in the musician's hand, `placeText`), or «ещё не
/// открывали» alone.
struct PolkaLibraryPlaceColumn: View {
    let place: PolkaLibraryFactsWords.Place
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            if place != .notOpened {
                Text(text["polkaLibrary.place"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
            PolkaLibraryFactsWords.placeText(place, plain: place == .notOpened ? PolkaType.caption : PolkaType.label,
                                             colour: place == .notOpened ? PolkaColor.textMuted : PolkaColor.ink, text: text)
                .polkaText(place == .notOpened ? PolkaType.caption : PolkaType.label)
                .monospacedDigit()
                .lineLimit(2)
        }
        .padding(.leading, PolkaMeasure.cardInset)
        .frame(width: PolkaMeasure.cardPlaceColumn, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth) }
    }
}

/// «Ваше место: 1–16» on one line: under the tags of a narrow card (L2-04) and at the end of a brief one (L2-06).
struct PolkaLibraryPlaceLine: View {
    let place: PolkaLibraryFactsWords.Place
    let text: UIText

    var body: some View {
        Group {
            if place == .notOpened {
                Text(PolkaLibraryFactsWords.placeWords(place, text: text)).foregroundStyle(PolkaColor.textMuted)
            } else {
                Text(text["polkaLibrary.place"] + " ").foregroundStyle(PolkaColor.textMuted)
                    + PolkaLibraryFactsWords.placeText(place, plain: PolkaType.label, colour: PolkaColor.ink, text: text)
            }
        }
        .polkaText(PolkaType.caption)
        .monospacedDigit()
        .lineLimit(1)
    }

    /// «Ваше место: такты 1–16», or «ещё не открывали».
    static func spoken(_ place: PolkaLibraryFactsWords.Place, text: UIText) -> String {
        let words = PolkaLibraryFactsWords.placeWords(place, spoken: true, text: text)
        return place == .notOpened ? words : text.format("polkaLibrary.place.line", words)
    }
}

extension LibrarySource {
    /// What a card lists of a piece (kit rules, «Порядок строк» 3; Andrei's answer 7 of 17.12): its materials in their
    /// order, the notes named by where they came from in place of «Ноты» («Ноты распознаны» from a scan or photos, «Ноты
    /// из записи» from a recording heard), the guitar's draft left out (it leaves the app in 2.0, 0041).
    static func onCard(_ sources: [LibrarySource]) -> [LibrarySource] {
        let named = sources.contains(.scanned) || sources.contains(.heard)
        return sources.filter { $0.polkaWords != nil && !(named && $0 == .notes) }
    }

    /// The materials in words, for VoiceOver: «PDF, Ноты распознаны».
    static func cardWords(_ sources: [LibrarySource], _ text: UIText) -> String {
        onCard(sources).compactMap { source in source.polkaWords.map { text[$0] } }.joined(separator: ", ")
    }

    /// The kit's icon of a material (canvas B-12, L2-05: «Ноты» note, «PDF» pdf, «Запись» wave, «Черновик» draft,
    /// «Пометки» pencil; the others by the kit's names); nil for the guitar's draft.
    var polkaIcon: PolkaIconName? {
        switch self {
        case .pdf: .pdf
        case .notes: .note
        case .scanned: .read
        case .heard: .approx
        case .recording: .wave
        case .photos: .camera
        case .midi: .keys
        case .marks: .pencil
        case .drafts: .draft
        case .guitar: nil
        }
    }

    /// The material's word (kit rules, «Порядок строк» 3), its key.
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
