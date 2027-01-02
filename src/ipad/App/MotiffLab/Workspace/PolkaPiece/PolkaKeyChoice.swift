import SwiftUI

/// The keys the musician may say the piece is in, the major ones beside the minor; in a popover at what asks for one.
struct PolkaKeyChoice: View {
    let keys: [StructureAnswer.NamedKey]
    let choose: (StructureAnswer.NamedKey) -> Void

    var body: some View {
        let columns = Dictionary(grouping: keys, by: \.mode).sorted { $0.key < $1.key }
        return ScrollView {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                ForEach(columns, id: \.key) { _, column in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(column, id: \.self) { other in
                            Button {
                                choose(other)
                            } label: {
                                Text(other.name).polkaText(PolkaType.body).padding(.horizontal, PolkaSpace.md)
                                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
                        }
                    }
                }
            }
            .fixedSize()
            .padding(PolkaSpace.sm)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
