import SwiftUI

/// A row of More, on the notes, the PDF and the recording alike (`MorePanel`, `PdfMore`,
/// `RecordingScreen`): the icon and the word, quiet.
struct MoreItem: View {
    let icon: String
    let word: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: icon)
                Text(word)
            }
        }
        .buttonStyle(DSButtonStyle(kind: .quiet))
    }
}
