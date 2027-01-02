import SwiftUI

/// What a question is about (canvas B-04, B-24, NT-14, NT-16): its places or «Вся пьеса», one for both parts of the assistant's panel,
/// over the ready questions and over the field.
struct PolkaAssistantAbout: View {
    let session: PolkaPieceSession
    @ObservedObject var desk: AssistantDesk
    @State private var adding = false
    /// How high the places are where they scroll.
    @State private var height = PolkaSize.contextChipHeight
    /// From a window back to the notes, where the place shows.
    @Environment(\.polkaPanelLeave) private var leave

    private var text: UIText { session.text }

    private var places: [PolkaAttachedPlace] { PolkaPieceAssistant(session).places }

    /// The places, one chip each and all alike, and «+» after the last, in as many rows as they need; more than the panel has
    /// room for scroll.
    var body: some View {
        Group {
            if let draft = PolkaPieceAssistant(session).draftPlace {
                // Which place it is, the draft says: no other can be asked about there.
                words(draft).padding(.trailing, PolkaSpace.md)
                    .background(PolkaColor.on, in: RoundedRectangle(cornerRadius: PolkaSize.contextChipRadius))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(draft.said)
                    .accessibilityIdentifier("ml-assistant-about")
            } else if places.count > PolkaAssistantMeasure.placesStill {
                ScrollView {
                    chips.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(height, PolkaAssistantMeasure.placesRoom))
                .polkaScrollsInBar()
            } else {
                chips
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.assistant.about"])
    }

    private var chips: some View {
        PolkaFlow(spacing: PolkaSpace.sm) {
            if places.isEmpty {
                whole
            } else {
                ForEach(places) { chip($0) }
                more
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(_ place: PolkaAttachedPlace) -> some View {
        HStack(spacing: 0) {
            Button { show(place) } label: { words(place.shown).padding(.trailing, PolkaSpace.xs) }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
                .accessibilityLabel(text.format("polkaPiece.assistant.about.show", place.shown.said))
                .accessibilityIdentifier("ml-assistant-about")
            Button { desk.place { $0.remove(place.ticks) } } label: {
                PolkaIcon(.x, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
            .accessibilityLabel(text.format("polkaPiece.assistant.about.remove", place.shown.said))
            .accessibilityIdentifier("ml-assistant-about-remove")
        }
        .background(PolkaColor.on, in: RoundedRectangle(cornerRadius: PolkaSize.contextChipRadius))
        .accessibilityElement(children: .contain)
    }

    /// «+»: what else the question may be about (NT-15).
    private var more: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaSize.contextChipRadius)
        let name = text["polkaPiece.assistant.add"]
        return Button { adding = true } label: {
            PolkaIcon(.plus, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .overlay {
                    shape.strokeBorder(PolkaColor.controlBorder, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, dash: PolkaSize.guessDash))
                }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.contextChipRadius))
        .accessibilityLabel(name)
        .help(name)
        .accessibilityIdentifier("ml-assistant-add")
        .polkaPopover(isPresented: $adding) {
            PolkaAssistantAddList(session: session, desk: desk) { adding = false }
        }
    }

    private var whole: some View {
        words(PolkaPanelPlace(name: text["polkaPiece.assistant.aboutPiece"], handwritten: false, bars: "", swatch: false))
            .padding(.trailing, PolkaSpace.md)
            .background(PolkaColor.on, in: RoundedRectangle(cornerRadius: PolkaSize.contextChipRadius))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-assistant-about")
    }

    private func words(_ place: PolkaPanelPlace) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.note, size: PolkaMeasure.iconMedium)
            if !place.name.isEmpty {
                Text(place.name).polkaText(place.handwritten ? PolkaType.handPlace : PolkaType.label).lineLimit(1)
                    .minimumScaleFactor(PolkaBar.leastScale)
            }
            if !place.bars.isEmpty { Text(place.bars).polkaText(PolkaType.label).lineLimit(1).fixedSize() }
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.md)
        .frame(minHeight: PolkaSize.contextChipHeight)
    }

    private func show(_ place: PolkaAttachedPlace) {
        PolkaPieceAssistant(session).show(place)
        leave?()
    }
}
