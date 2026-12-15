import SwiftUI
import UniformTypeIdentifiers

struct AwayPieceSheet: View {
    let prompt: AwayPrompt
    let text: UIText
    /// «Проверить папку»; nil when no folder is known here.
    let recheck: (() -> Void)?
    /// Opens the piece with its PDF found.
    let open: (AwayFound) async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var choosing = false
    @State private var problem: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(heading)
                .dsType(.title)
                .foregroundStyle(Color.ds("ink"))
                .accessibilityAddTraits(.isHeader)
            Text(line)
                .dsType(.body)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            Text(place)
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
            if let problem {
                Text(problem).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                Spacer(minLength: 0)
                Button(text["folderImport.notNow"]) { dismiss() }
                    .buttonStyle(DSButtonStyle(kind: .quiet))
                Button(text["originals.relink"]) { choosing = true }
                    .buttonStyle(DSButtonStyle(kind: recheck == nil ? .primary : .secondary))
                if let recheck {
                    Button(text["folderImport.recheck"]) {
                        dismiss()
                        recheck()
                    }
                    .buttonStyle(DSButtonStyle(kind: .primary))
                }
            }
            .disabled(busy)
        }
        .padding(CGFloat.ds("s-6"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface").ignoresSafeArea())
        .presentationDetents([.medium])
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.pdf]) { result in
            guard case .success(let picked) = result else { return }
            Task { await relink(picked) }
        }
    }

    private var heading: String {
        switch prompt.reason {
        case .missing: text["folderImport.missingTitle"]
        case .offline: text["folderImport.offlineTitle"]
        case .folderLost: text["folderImport.folderLostTitle"]
        case .changed: text["originals.changed"]
        case .elsewhere, .unreadable: text["folderImport.awayTitle"]
        }
    }

    private var line: String {
        switch prompt.reason {
        case .missing: text["folderImport.missingLine"]
        case .offline: text["folderImport.offlineLine"]
        case .folderLost(let place): text.format("folderImport.folderLostLine", place)
        case .changed: text["folderImport.changedLine"]
        case .elsewhere: OriginalAway.of(prompt.summary).map { $0.text(text) } ?? text["originals.nowhere"]
        case .unreadable: text["originals.unreadable"]
        }
    }

    /// The piece and where its PDF was: «Ballade No. 1 · Шопен › Баллады».
    private var place: String {
        let original = prompt.summary.originals.first(where: \.isDocument)
        let folder = original?.folder.flatMap { $0.isEmpty ? nil : $0.replacingOccurrences(of: "/", with: " › ") }
        return [prompt.title, folder ?? original?.fileName].compactMap { $0 }.joined(separator: " · ")
    }

    private func relink(_ picked: URL) async {
        busy = true
        defer { busy = false }
        switch await AwayPdf.relink(picked, piece: prompt.url, prompt.summary) {
        case .success(let found):
            dismiss()
            await open(found)
        case .failure(.changed):
            problem = text["originals.otherFile"]
        case .failure(let reason):
            problem = reason == .offline ? text["originals.offline"] : text["originals.unreadable"]
        }
    }
}
