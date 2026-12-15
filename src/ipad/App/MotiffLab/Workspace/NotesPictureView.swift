import SwiftUI

/// The notes' last picture over the score's page while the page is held out of sight (`ScoreController.picture`), where
/// it fits the page; it fades as the page lands. It never takes a touch: before the page lands nothing under it acts, and
/// from then the page takes them (E-switch-2).
struct NotesPictureView: View {
    let picture: NotesPicture.Kept?
    let dark: Bool
    /// Whether the picture shows, decided on the page's first frame with a size: a page that comes to the picture's size
    /// only later (the assistant's panel making room) never shows it mid-way; false for good once the page no longer fits.
    @State private var shows: Bool?

    var body: some View {
        GeometryReader { page in
            let fits = picture?.fits(page.size, dark: dark) ?? false
            Color.clear
                .overlay {
                    if let picture, fits, shows == true {
                        Image(uiImage: picture.image)
                            .resizable()
                            .transition(.opacity)
                            .onAppear { ProbeCounts.shared.mark("picture") }
                    }
                }
                .onChange(of: page.size, initial: true) { _, size in
                    if shows == nil, size.width > 1, size.height > 1 { shows = picture?.fits(size, dark: dark) ?? false }
                }
                .onChange(of: fits) { _, now in
                    if !now { shows = false }
                }
        }
        .animation(.ds("t-fast"), value: picture == nil)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
