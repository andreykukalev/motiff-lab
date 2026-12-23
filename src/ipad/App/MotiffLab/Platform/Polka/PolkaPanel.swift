import SwiftUI

/// The place a panel is about, in its row under the header (kit: «строка места 44»; «Весь холст в виде «Лист на
/// пюпитре»», 21.12: no words «о месте»; canvas B-15): the place's name (in the musician's hand for their own phrase)
/// and its bars, or the bars alone as its name («10–13», Andrei's answer 5 of 22.12). `note` is the footnote of what
/// the panel lists, folded into an (i) at the row's end. A row that is
/// about the piece's phrases and no one place has no swatch (`swatch` false: «9 фраз · такты 1–39», canvas F-04).
struct PolkaPanelPlace: Equatable {
    let name: String
    let handwritten: Bool
    let bars: String
    /// What VoiceOver says of the place where its name is numerals alone («такты 10–13» for «10–13»); nil: the name.
    var spoken: String?
    /// What VoiceOver says of `bars`, which are numerals («такты 5–8» for «5–8», «с затакта по такт 39»).
    var barsSpoken: String?
    var note: String?
    var swatch = true

    /// The row as VoiceOver says it: the name, the bars in words and the footnote; never the numerals read as numbers.
    var said: String {
        [spoken ?? name, barsSpoken ?? bars, note ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// A panel (kit rules, «Компоненты и состояния» and «Области»): `ground` under a `paper` header 60 high with its title in
/// `title-panel`, the icon of what it holds as an outline (21.12: no black tile behind it; canvas B-147, B-148) and a
/// close button of 44, a row of 44 under it (the place's, or the panel's own), the content and the buttons at its foot. The
/// assistant's icon alone stands on a brass disc (`brassIcon`; canvas B-24). In landscape it stands on the right, 376 wide, its left edge a `control-border` line; in portrait
/// it rises from the bottom and its top edge has the line, with «Выше или ниже» in the header's `accessory` (P-02).
/// Its width and height are the screen's to set; one panel at a time is the screen's rule too.
struct PolkaPanel<Row: View, Content: View, Accessory: View, Footer: View>: View {
    let title: String
    /// The title as VoiceOver says it where it writes bars in numerals; nil: the title.
    let titleSpoken: String?
    let icon: PolkaIconName?
    let brassIcon: Bool
    let row: Row
    /// The side the panel meets the notes on: `.leading` on the right of the screen, `.top` from the bottom.
    let edge: Edge
    let close: PolkaAction
    let accessory: Accessory
    let content: Content
    let footer: Footer

    init(title: String, titleSpoken: String? = nil, icon: PolkaIconName? = nil, brassIcon: Bool = false, row: Row, edge: Edge = .leading, close: PolkaAction,
         @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.title = title
        self.titleSpoken = titleSpoken
        self.icon = icon
        self.brassIcon = brassIcon
        self.row = row
        self.edge = edge
        self.close = close
        self.accessory = accessory()
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            row
            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(PolkaSpace.xl)
            }
            footer
        }
        .background(PolkaColor.ground)
        .overlay(alignment: edge == .top ? .top : .leading) {
            Rectangle().fill(PolkaColor.controlBorder)
                .frame(width: edge == .top ? nil : PolkaMeasure.controlBorderWidth,
                       height: edge == .top ? PolkaMeasure.controlBorderWidth : nil)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(titleSpoken ?? title)
    }

    private var header: some View {
        HStack(spacing: PolkaSpace.md) {
            if let icon {
                PolkaIcon(icon, size: brassIcon ? PolkaMeasure.iconMedium : PolkaMeasure.iconLarge)
                    .frame(width: PolkaSize.panelIconTile, height: PolkaSize.panelIconTile)
                    .foregroundStyle(brassIcon ? PolkaColor.onBrass : PolkaColor.ink)
                    .background(brassIcon ? PolkaColor.brass : Color.clear, in: Circle())
            }
            Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink).lineLimit(1)
                .accessibilityLabel(titleSpoken ?? title)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            accessory
            Button(action: close.perform) {
                PolkaIcon(.x, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
            .accessibilityLabel(close.title)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minHeight: PolkaSize.panelHeader)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
    }
}

extension PolkaPanel where Row == PolkaPanelPlaceRow? {
    /// A panel about a `place`, in its row under the header; nil for a panel about none, which has no row.
    init(title: String, titleSpoken: String? = nil, icon: PolkaIconName? = nil, place: PolkaPanelPlace? = nil, edge: Edge = .leading, close: PolkaAction,
         @ViewBuilder accessory: () -> Accessory, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) {
        self.init(title: title, titleSpoken: titleSpoken, icon: icon, row: place.map { PolkaPanelPlaceRow(place: $0) }, edge: edge, close: close,
                  accessory: accessory, content: content, footer: footer)
    }
}

/// The panel's row of the place: a swatch of the selected place (`band` between `edge` lines), the name, the bars, and
/// the (i) of its footnote, whose words a touch shows under the row and VoiceOver reads with it.
struct PolkaPanelPlaceRow: View {
    let place: PolkaPanelPlace
    @State private var noteShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaPanelPlaceWords(place: place)
                Spacer(minLength: 0)
                if let note = place.note { PolkaInfoButton(detail: note, shown: $noteShown) }
            }
            .frame(minHeight: PolkaSize.panelContext)
            if noteShown, let note = place.note { PolkaInfoText(detail: note).padding(.bottom, PolkaSpace.sm) }
        }
        .padding(.horizontal, PolkaSpace.lg)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(place.said)
    }
}

/// A place as a panel's row writes it: its swatch, its name (in the musician's hand for their own) and its bars.
struct PolkaPanelPlaceWords: View {
    let place: PolkaPanelPlace

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            if place.swatch { PolkaPlaceSwatch() }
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
    var body: some View {
        Rectangle().fill(PolkaColor.band)
            .overlay(alignment: .leading) { Rectangle().fill(PolkaColor.edge).frame(width: PolkaMeasure.placeEdge) }
            .overlay(alignment: .trailing) { Rectangle().fill(PolkaColor.edge).frame(width: PolkaMeasure.placeEdge) }
            .frame(width: PolkaSize.placeSwatch.width, height: PolkaSize.placeSwatch.height)
            .accessibilityHidden(true)
    }
}

/// A thin rule across its container, `line` (the panel's header and place row; an answer's actions) or the colour given
/// (`hair` under a library row).
struct PolkaRule: View {
    var colour = PolkaColor.line

    var body: some View {
        Rectangle().fill(colour).frame(height: PolkaSize.lineWidth)
    }
}
