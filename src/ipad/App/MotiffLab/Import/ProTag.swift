import SwiftUI

/// Pro, in plum (0018): what Motiff Lab's server or AI does.
struct ProTag: View {
    var body: some View {
        Text("Pro")
            .font(DesignTokens.font(weight: 600, size: 12, relativeTo: .caption))
            .foregroundStyle(Color.ds("plum"))
            .padding(.horizontal, CGFloat.ds("s-2"))
            .background(Color.ds("plum-tint"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")))
    }
}
