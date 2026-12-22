import SwiftUI

/// «Метки приёмов» of the library (kit «Полка», «Метки приёмов»; canvas T-03; brief 4.11.10, 4.11.11, 6.8.2 item
/// 10): the musician's labels, each by hand with how many places carry it and nothing else counted, and beside them
/// the places of the label chosen (PolkaLibraryLabelPlaces), by the library's pieces and their bars or by when the
/// label was put. Under the labels «Переименовать, удалить» opens their dialog. Narrower than 640 the labels stand in
/// a row over the places. With no label yet (kit rules 108, «Метки приёмов»; canvas T-06; Andrei's answer 4 of 22.12):
/// «Меток нет» and the button of the piece opened last, «Открыть «К Элизе»», no button where there is none, and no
/// explanation or call to put labels. The catalogue is music-core's (LabelCatalogue); the app proposes no label.
struct PolkaLibraryLabels: View {
    @ObservedObject var browser: PolkaLibraryBrowser
    @ObservedObject var catalogue: LabelCatalogue
    /// The section's title stands here (landscape); in portrait the screen's bar holds it.
    let titled: Bool
    let narrow: Bool
    let text: UIText
    /// A place opened from the list, walked along its label, or two of them side by side.
    let open: (PolkaLabelArrival) -> Void
    /// «Переименовать, удалить».
    let edit: () -> Void
    /// «Открыть «К Элизе»», the piece opened last, which the empty section offers; nil where there is none.
    let last: PolkaAction?

    /// The label whose places show: the one chosen, while a place still carries it, else the first.
    static func shown(_ chosen: String?, in labels: [LabelsAnswer.Label]) -> LabelsAnswer.Label? {
        labels.first { $0.name == chosen } ?? labels.first
    }

    var body: some View {
        let labels = catalogue.listed.labels
        let shown = Self.shown(browser.label, in: labels)
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if titled {
                Text(text["polkaLibrary.labels"]).polkaText(PolkaType.display).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .frame(minHeight: PolkaSize.touchMin)
            }
            if let shown {
                if narrow {
                    row(labels, shown)
                    places(shown)
                } else {
                    HStack(alignment: .top, spacing: PolkaSpace.xl) {
                        column(labels, shown).frame(width: PolkaMeasure.labelColumnWidth)
                        places(shown)
                    }
                }
            } else {
                PolkaMissingLine(words: text["polkaLibrary.labels.none"], action: last,
                                 hint: text["polkaLibrary.labels.none.open.hint"], alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, PolkaSpace.xxxl)
                    .accessibilityIdentifier("ml-library-labels-none")
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("ml-library-labels")
    }

    private func places(_ label: LabelsAnswer.Label) -> some View {
        PolkaLibraryLabelPlaces(label: label, order: $browser.labelOrder, catalogue: catalogue, text: text, open: open)
            .id(label.name)
    }

    /// The labels in a column (canvas T-03, 250 wide), the one on most places first, then «Переименовать, удалить».
    private func column(_ labels: [LabelsAnswer.Label], _ shown: LabelsAnswer.Label) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                ForEach(labels) { label in
                    button(label, chosen: label == shown)
                }
                editButton
            }
        }
    }

    /// The labels in a row over the places, where the screen is narrow.
    private func row(_ labels: [LabelsAnswer.Label], _ shown: LabelsAnswer.Label) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: PolkaSpace.sm) {
                ForEach(labels) { label in
                    button(label, chosen: label == shown).fixedSize()
                }
                editButton.fixedSize()
            }
        }
    }

    private var editButton: some View {
        Button(text["polkaLibrary.labels.edit"], action: edit)
            .buttonStyle(.polka(.text, place: .panel))
            .polkaTextButtonAtColumnStart()
            .padding(.leading, PolkaSpace.sm)
            .accessibilityIdentifier("ml-library-labels-edit")
    }

    /// A label: the kit's tag, its name by hand and how many places carry it; chosen, lit as a section is.
    private func button(_ label: LabelsAnswer.Label, chosen: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return Button {
            browser.label = label.name
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.mtag, size: PolkaMeasure.iconSmall)
                Text(label.name).polkaText(PolkaType.handMark.sized(PolkaMeasure.labelChipText)).lineLimit(1)
                Spacer(minLength: PolkaSpace.sm)
                Text(String(label.places)).polkaText(PolkaType.small).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity, minHeight: PolkaMeasure.labelMenuRow)
            .background(chosen ? PolkaColor.band : Color.clear, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.placeEdge) }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaSelected(chosen)
        .accessibilityLabel(text.format("polkaLibrary.labels.spoken", label.name, text.count("polkaPiece.label.places", label.places)))
    }
}
