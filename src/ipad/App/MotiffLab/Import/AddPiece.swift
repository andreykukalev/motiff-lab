import SwiftUI
import UniformTypeIdentifiers

/// Add piece (0018 section 9): a file, a folder, photos of pages or a recording, each added on the device and free (v1.1,
/// finding 29: a recording too, recognised later in Sources). Since v1.12 (plan item 5, the lead's decision 1) the ways
/// are chosen where the player is, «Добавить пьесу»'s menu (`AddPieceMenu`) in the library and its panel, or a card of the
/// first-launch page, and one host presents the way chosen (`addingPieces`): never a sheet of the same cards over them.
/// Andrei's own builds add «По ссылке YouTube» (`youtube`, src/ipad/App/project.internal.yml): a video's sound fetched by the
/// iPad becomes a recording piece; no other build has it.
enum AddPieceWay: String, CaseIterable, Identifiable, Sendable {
    case file, folder, photos, recording
    #if INTERNAL_TOOLS
    case youtube
    #endif

    var id: String { rawValue }

    /// What «Открыть файл» takes (ADD-01): what the library opens, and a JPEG or PNG, a piece of one page.
    static let openable: [UTType] = OpenPiece.openable + PhotoPiece.images

    var icon: String {
        switch self {
        case .file: "file"
        case .folder: "folder"
        case .photos: "camera"
        case .recording: "mic"
        #if INTERNAL_TOOLS
        case .youtube: "fromRec"
        #endif
        }
    }

    func title(_ text: UIText) -> String {
        switch self {
        case .file: text["library.openFile"]
        case .folder: text["folderImport.addFolder"]
        case .photos: text["photos.addTitle"]
        case .recording: text["library.fromRecording"]
        #if INTERNAL_TOOLS
        case .youtube: text[YouTubeAudio.titleKey]
        #endif
        }
    }

    /// What it is for, in plain words (the UI assessment of 2026-12-05: no list of formats first).
    func line(_ text: UIText) -> String {
        switch self {
        case .file: text["addPiece.fileLine"]
        case .folder: text["addPiece.folderLine"]
        case .photos: text["addPiece.photosLine"]
        case .recording: text["addPiece.recordingLine"]
        #if INTERNAL_TOOLS
        case .youtube: text[YouTubeAudio.lineKey]
        #endif
        }
    }

    /// What it takes and what becomes of it, the quieter second line.
    func detail(_ text: UIText) -> String {
        switch self {
        case .file: text["library.openFileHintHere"]
        case .folder: text["folderImport.addFolderHint"]
        case .photos: text["photos.addHint"]
        case .recording: text["library.fromRecordingHint"]
        #if INTERNAL_TOOLS
        case .youtube: text[YouTubeAudio.detailKey]
        #endif
        }
    }
}

extension View {
    /// The host of the ways in (`AddPieceWays`): the way set in `way`, wherever it was chosen, opens its chooser here.
    func addingPieces(
        _ way: Binding<AddPieceWay?>, text: UIText, picked: @escaping (Result<URL, Error>) -> Void, folder: @escaping (Result<URL, Error>) -> Void
    ) -> some View {
        modifier(AddPieceWays(way: way, text: text, picked: picked, folder: folder))
    }
}

/// Presents the way chosen: Files for a file, a folder or a recording, the review of photos for photos. A picture picked
/// with «Открыть файл» and a recording become a piece here, then `picked` opens its project file; why one made no piece is
/// an alert, which shows over the library and over a piece alike (E-first-3). Each file importer stands on a view of its
/// own: a second importer on a view that holds another is not shown.
struct AddPieceWays: ViewModifier {
    @Binding var way: AddPieceWay?
    let text: UIText
    /// A file to open, or the project file of a piece made here (photos, a picture, a recording).
    let picked: (Result<URL, Error>) -> Void
    /// «Добавить папку» (version 0.5): a folder picked in Files, to look through. The folder is only read.
    let folder: (Result<URL, Error>) -> Void
    /// A picture or a recording is being made a piece: nothing else is chosen meanwhile (E-first-4).
    @State private var making = false
    /// Why the picture or the recording picked made no piece.
    @State private var problem: String?
    #if INTERNAL_TOOLS
    /// The YouTube link being typed or pasted (`youtube`, Andrei's own builds).
    @State private var link = ""
    #endif

    func body(content: Content) -> some View {
        content
            .disabled(making)
            .overlay { if making { ProgressView() } }
            // A JPEG or PNG becomes a piece of one page here, as a photo of a page does, and opens as its project file.
            .background {
                chooser(.file, AddPieceWay.openable) { result in
                    guard case .success(let url) = result, PhotoPiece.isImage(url) else { return picked(result) }
                    Task { await make { await PhotoPiece.make(image: url, text: text) } }
                }
            }
            .background { chooser(.folder, [.folder], then: folder) }
            // From a recording (v1.1, finding 29; ADR 0030): added as it is, free and on this iPad, as the only original of a
            // new piece (`RecordingPiece`); nothing is heard here, its notes are recognised later in Sources.
            .background {
                chooser(.recording, RecordingHearing.recordings) { result in
                    guard case .success(let url) = result else { return }
                    Task { await make { await RecordingPiece.make(url, text: text) } }
                }
            }
            #if INTERNAL_TOOLS
            // From a YouTube link (Andrei's own builds): the link asked for, the video's sound fetched and made a piece as a
            // recording picked in Files is (`YouTubeAudio`).
            .background {
                Color.clear
                    .alert(text[YouTubeAudio.titleKey], isPresented: shown(.youtube)) {
                        TextField("https://youtu.be/…", text: $link)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button(text[YouTubeAudio.addKey]) {
                            let given = link
                            link = ""
                            Task { await make { await YouTubeAudio.piece(given, text: text) } }
                        }
                        Button(text["common.cancel"], role: .cancel) { link = "" }
                    } message: {
                        Text(text[YouTubeAudio.promptKey])
                    }
                    .accessibilityHidden(true)
            }
            #endif
            // Photos of pages (v0.4): pages photographed in a row, or picked in Photos or Files, become one PDF piece.
            .fullScreenCover(isPresented: shown(.photos)) {
                PhotoReviewScreen(text: text) { url in picked(.success(url)) }
            }
            .alert(text["addPiece.notAdded"], isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            } message: {
                Text(problem ?? "")
            }
    }

    /// Files for one way, on a view of its own.
    private func chooser(_ one: AddPieceWay, _ types: [UTType], then: @escaping (Result<URL, Error>) -> Void) -> some View {
        Color.clear
            .fileImporter(isPresented: shown(one), allowedContentTypes: types, onCompletion: then)
            .accessibilityHidden(true)
    }

    /// Whether `one` is the way chosen; its chooser closed, none is.
    private func shown(_ one: AddPieceWay) -> Binding<Bool> {
        Binding(get: { way == one }, set: { if !$0 && way == one { way = nil } })
    }

    /// A piece made of what was picked, opened as the project file it was saved to; why not, said.
    private func make(_ piece: () async -> Result<URL, ProjectError>) async {
        making = true
        defer { making = false }
        switch await piece() {
        case .success(let project): picked(.success(project))
        case .failure(let failure): problem = failure.message
        }
    }
}

/// «Добавить пьесу»'s menu (the library's header and its panel, v1.12): each way its icon, name and plain line, then the
/// example piece, which the sheet before held too, so «К Элизе» can be opened again once the library has pieces, and
/// after it what the library adds there (`more`: «Начать с классики», v1.17).
struct AddPieceMenu<More: View>: View {
    let text: UIText
    let choose: (AddPieceWay) -> Void
    let demo: () -> Void
    @ViewBuilder let more: () -> More

    var body: some View {
        Section {
            ForEach(AddPieceWay.allCases) { way in
                Button {
                    choose(way)
                } label: {
                    Label(way.title(text), image: Icon.asset(way.icon))
                    Text(way.line(text))
                }
            }
        }
        Section {
            Button(action: demo) {
                Label(text["library.demo"], image: Icon.asset("play"))
            }
            more()
        }
    }
}

/// One way in as a card (the first-launch page): its icon, its name, what it is for and, quieter, what it takes. Every way
/// in runs on the device and is free (v1.1, finding 29: a recording's card lost its Pro tag and the line on where its
/// sound goes, said now when it is recognised in Sources).
struct AddRoute: View {
    let way: AddPieceWay
    let text: UIText

    var body: some View {
        HStack(alignment: .top, spacing: CGFloat.ds("s-3")) {
            Icon(name: way.icon, size: CGFloat.ds("icon-l"))
                .foregroundStyle(Color.ds("accent"))
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                Text(way.title(text))
                    .dsType(.bodyStrong)
                    .foregroundStyle(Color.ds("ink"))
                Text(way.line(text))
                    .dsType(.body)
                    .foregroundStyle(Color.ds("ink"))
                    .fixedSize(horizontal: false, vertical: true)
                Text(way.detail(text))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(CGFloat.ds("s-4"))
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
        .contentShape(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
    }
}
