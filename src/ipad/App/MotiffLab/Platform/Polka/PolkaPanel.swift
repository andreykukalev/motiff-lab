import SwiftUI

/// The place a panel is about, in its row under the header (kit: «строка места 44»; «Весь холст в виде «Лист на
/// пюпитре»», 21.12: no words «о месте»; canvas B-15): the place's name (in the musician's hand for their own phrase)
/// and its bars, or the bars alone as its name («10–13», Andrei's answer 5 of 22.12). `note` is the footnote of what
/// the panel lists, folded into an (i) at the row's end. A row that is
/// about the piece's phrases and no one place has no swatch (`swatch` false: «9 фраз · такты 1–39», canvas F-04).
struct PolkaPanelPlace: Equatable {
    let name: String
    let handwritten: Bool
    var bars: String
    /// What is done with it, before its name («меняется»; canvas B-30).
    var before: String?
    /// What VoiceOver says of the place where its name is numerals alone («такты 10–13» for «10–13»); nil: the name.
    var spoken: String?
    /// What VoiceOver says of `bars`, which are numerals («такты 5–8» for «5–8», «с затакта по такт 39»).
    var barsSpoken: String?
    var note: String?
    var swatch = true
    /// The place is the one with the cursor, which the musician did not choose: its swatch is dashed (canvas IN-32).
    var offered = false

    /// The place by its name alone.
    var named: PolkaPanelPlace {
        var named = self
        named.bars = ""
        return named
    }

    /// The row as VoiceOver says it: the name, the bars in words and the footnote; never the numerals read as numbers.
    var said: String {
        [[before, spoken ?? name].compactMap { $0 }.joined(separator: " "), barsSpoken ?? bars, note ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// A panel (kit rules, «Компоненты и состояния» and «Боковая панель и страница»): `ground` under its header (PolkaPanelHeader,
/// or a window's PolkaPanelWindowBar), a row of 44 under it (the place's, or the panel's own), the content and the buttons at its
/// foot. At the side its left edge is a `control-border` line (`edged`); narrower than the kit's 376 (`narrow`: 320, or a
/// window) its content stands closer to its sides (canvas NE-02, NE-24); `flush`, a list goes from side to side (NT-05).
/// Its width and height are the screen's to set; one panel at a time is the screen's rule too.
struct PolkaPanel<Header: View, Row: View, Content: View, Footer: View>: View {
    /// What VoiceOver calls the panel: its title.
    let name: String
    let row: Row
    var narrow = false
    var edged = true
    var flush = false
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            // One bar: a touch between the × and the (i) under it is the nearer one's.
            VStack(spacing: 0) {
                header
                row
            }
            .polkaCatches()
            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(flush ? 0 : narrow ? PolkaSpace.lg : PolkaSpace.xl)
            }
            VStack(spacing: 0) { footer }.polkaCatches()
        }
        .background(PolkaSurface.panel.tone)
        .overlay(alignment: .leading) {
            if edged { Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(name)
    }
}

/// The panel's row of the place: a swatch of the selected place (`band` between `edge` lines), the name, the bars, and
/// the (i) of its footnote, whose words a touch shows under the row and VoiceOver reads with it. Its words grow as the
/// header's do, and the row with them (E-shelf26-12). The way `back` begins it and the place is at its end (kit rules,
/// «‹ Инструменты»), its name alone where a narrow panel has no room for the bars too, under it in a large text, which leaves no
/// room for both. A tool with no place has the way alone.
struct PolkaPanelPlaceRow: View {
    let place: PolkaPanelPlace?
    var back: PolkaPanelBack?
    @State private var noteShown = false
    @Environment(\.dynamicTypeSize) private var size

    /// The way back and the place, one after another or, in a large text, one under another.
    private var line: AnyLayout {
        size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: PolkaSpace.sm))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            line {
                if let back { PolkaPanelBackButton(back: back) }
                if back != nil, !size.isAccessibilitySize { Spacer(minLength: 0) }
                said.layoutPriority(1)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.panelContext, alignment: .leading)
            // A low panel would otherwise take the row's height back from words higher than 44.
            .fixedSize(horizontal: false, vertical: true)
            if noteShown, let note = place?.note { PolkaInfoText(detail: note).padding(.bottom, PolkaSpace.sm) }
        }
        .padding(.leading, back == nil ? PolkaSpace.lg : PolkaBarMeasure.backLead)
        .padding(.trailing, PolkaSpace.lg)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }

    /// The place and its (i), one element for VoiceOver.
    @ViewBuilder private var said: some View {
        if let place {
            HStack(spacing: PolkaSpace.sm) {
                ViewThatFits(in: .horizontal) {
                    PolkaPanelPlaceWords(place: place)
                    PolkaPanelPlaceWords(place: place.named)
                }
                if back == nil { Spacer(minLength: 0) }
                if let note = place.note { PolkaInfoButton(detail: note, shown: $noteShown) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(place.said)
        }
    }
}

/// A place as a panel's row writes it: its swatch, its name (in the musician's hand for their own) and its bars.
struct PolkaPanelPlaceWords: View {
    let place: PolkaPanelPlace

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            if place.swatch { PolkaPlaceSwatch(offered: place.offered) }
            if let before = place.before { Text(before).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1) }
            Text(place.name)
                .polkaText(place.handwritten ? PolkaType.handPlace : PolkaType.label)
                .foregroundStyle(place.handwritten ? PolkaColor.pencil : PolkaColor.ink)
                .lineLimit(1)
            if !place.bars.isEmpty {
                Text(place.bars).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
            }
        }
    }
}

/// The swatch of the selected place (`size.place-swatch`: `band` between `edge` lines), before what is said of a place:
/// a panel's row of the place, a saved segment of a recording in its list (B-148).
struct PolkaPlaceSwatch: View {
    /// Taken and not chosen: a dashed frame alone.
    var offered = false

    var body: some View {
        Rectangle().fill(offered ? Color.clear : PolkaColor.on)
            .overlay(alignment: .leading) { edge }
            .overlay(alignment: .trailing) { edge }
            .overlay {
                if offered {
                    RoundedRectangle(cornerRadius: PolkaRadius.xs)
                        .strokeBorder(PolkaColor.textMuted, style: StrokeStyle(lineWidth: PolkaMeasure.placeEdge, dash: [PolkaMeasure.placeOfferDashGap, PolkaMeasure.placeOfferDashGap]))
                }
            }
            .frame(width: PolkaSize.placeSwatch.width, height: PolkaSize.placeSwatch.height)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var edge: some View {
        if !offered { Rectangle().fill(PolkaColor.edge).frame(width: PolkaMeasure.placeEdge) }
    }
}

/// A thin rule across its container, `line` (the panel's header and place row; an answer's actions) or the colour given
/// (`line` under a library row).
struct PolkaRule: View {
    var colour = PolkaColor.line

    var body: some View {
        Rectangle().fill(colour).frame(height: PolkaSize.lineWidth)
    }
}

/// The rule between two groups of a row: upright, `line`; `height` nil, as high as the row.
struct PolkaUpright: View {
    var height: CGFloat?

    var body: some View {
        Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth, height: height).accessibilityHidden(true)
    }
}
