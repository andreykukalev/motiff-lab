import SwiftUI

/// What «+» beside the question's places opens (canvas NT-15): «Вся пьеса» in their stead, «Отметить в нотах», and the
/// musician's own phrases and bookmarks that are not among them yet.
struct PolkaAssistantAddList: View {
    let session: PolkaPieceSession
    let desk: AssistantDesk
    let close: () -> Void
    @Environment(\.polkaPopoverWidth) private var room

    private var text: UIText { session.text }

    var body: some View {
        let places = PolkaAskedPlaces(session)
        VStack(alignment: .leading, spacing: 0) {
            row(title: text["polkaPiece.assistant.aboutPiece"], detail: text["polkaPiece.assistant.add.whole"], id: "ml-assistant-add-whole") {
                PolkaIcon(.note, size: PolkaMeasure.iconLarge)
            } action: {
                desk.place { $0.whole() }
            }
            PolkaRule()
            row(title: text["polkaPiece.assistant.add.mark"], id: "ml-assistant-add-mark") {
                PolkaIcon(.hand, size: PolkaMeasure.iconLarge)
            } action: {
                PolkaPieceAssistant(session).mark()
            }
            group(text["polkaPiece.phrases"], places.freePhrases) { PolkaIcon(.phrases, size: PolkaMeasure.iconLarge) }
            group(text["polkaPiece.bookmarks"], places.freeBookmarks) {
                PolkaSign(.bookmarkOn, size: CGSize(width: PolkaMeasure.iconLarge, height: PolkaMeasure.iconLarge))
            }
        }
        .frame(width: min(PolkaAssistantMeasure.addWidth, room ?? .infinity))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-assistant-add-list")
    }

    @ViewBuilder private func group<Sign: View>(_ title: String, _ places: [PolkaAttachedPlace], @ViewBuilder sign: @escaping () -> Sign) -> some View {
        if !places.isEmpty {
            PolkaRule()
            Text(title).polkaText(PolkaType.label.sized(PolkaAssistantMeasure.addHeading)).foregroundStyle(PolkaColor.textMuted)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.top, PolkaSpace.md)
                .padding(.bottom, PolkaSpace.sm)
                .accessibilityAddTraits(.isHeader)
            ForEach(places) { place in
                PolkaRule()
                row(title: place.shown.name, handwritten: place.shown.handwritten, detail: place.shown.bars, spoken: place.shown.said,
                    id: "ml-assistant-add-place", sign: sign) {
                    desk.place { $0.add(place.ticks) }
                }
            }
        }
    }

    private func row<Sign: View>(title: String, handwritten: Bool = false, detail: String = "", spoken: String? = nil, id: String,
                                 @ViewBuilder sign: () -> Sign, action: @escaping () -> Void) -> some View {
        Button {
            close()
            action()
        } label: {
            HStack(spacing: PolkaSpace.md) {
                sign()
                Text(title).polkaText(handwritten ? PolkaType.handPlace : PolkaType.answerLead).lineLimit(handwritten ? 1 : nil)
                    .minimumScaleFactor(PolkaBar.leastScale).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if !detail.isEmpty { Text(detail).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).lineLimit(1).fixedSize() }
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .frame(maxWidth: .infinity, minHeight: PolkaAssistantMeasure.addRow, alignment: .leading)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(spoken ?? [title, detail].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityIdentifier(id)
    }
}
