import SwiftUI

/// A piece that is only its recording, while it has no notes (v1.1, finding 29, Andrei's answer 3 of 2026-11-19): the
/// recording's waveform across the room between the strips of «Пюпитр» (spec score-reading §2, v1.7 e-2) with the play
/// cursor, a tap putting the sound there, and on the bottom shelf the same small player as over the notes and the PDF
/// (`RecordingViewCapsule`), where the notes' shelf has Play. Nothing is trimmed or edited. The top strip holds the score's
/// bar (Back, the title, which opens the Contents, and More with Sources, where the notes' bar has them, v1.11 plan item 1);
/// in Sources «Распознать · Pro» on the recording's row hears its notes, which
/// become the piece's working notes under the recording, and the piece then opens again as notes, its switch with
/// «Ноты», as a PDF piece does.
struct RecordingScreen: View {
    let piece: OpenPiece
    /// Opens the piece's project file again in this screen's place: on its notes once they are heard.
    let reopen: ((Landing) async -> Void)?
    @StateObject private var sources = SourcesController()
    @StateObject private var originals = OriginalsController()
    @State private var sourcesOpen = false
    @State private var contentsOpen = false
    @State private var moreOpen = false
    @State private var wave: RecordingWave?
    /// The waveform was read, or could not be.
    @State private var waveRead = false
    /// The piece is being handed over: once is enough.
    @State private var handingOver = false
    private let text = UIText.current
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    /// The recording's sound kept on this iPad, by the project's id and the recording's.
    private var sound: URL? {
        guard let project = piece.own?.id, let recording = piece.recording else { return nil }
        return OriginalSounds.file(project: project, original: recording)
    }

    var body: some View {
        // The strips as on the notes and the PDF (`Strips`), the waveform in the room between them.
        Strips { barWidth, _ in
            bar(width: barWidth)
        } room: { room, _ in
            waveArea
                .padding(CGFloat.ds("s-6"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.ds("desk"))
                .overlay(alignment: .bottom) {
                    if let toast = sources.toast {
                        // What was just done in Sources, over the foot of the room as on the notes.
                        SourcesToastView(sources: sources, toast: toast, text: text)
                            .padding(.bottom, CGFloat.ds("s-3"))
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .bottom) {
                    if sourcesOpen {
                        SourcesSheet(sources: sources, versions: nil, originals: originals, text: text, current: piece.recording, close: { sourcesOpen = false })
                        .modifier(BottomPanel(height: room.height / 2))
                    }
                }
                .animation(.ds("t-base"), value: sourcesOpen)
        } shelf: {
            shelf
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            // Only while the screen is there: switched away meanwhile, the way back would hold it (#681).
            if !Task.isCancelled { sources.reopen = { await reopenHere() } }
            await sources.load(piece: piece.id, file: piece.file)
            await originals.load(piece)
            if let toast = SourcesHandover.toast(for: piece.file) { sources.toast = toast }
            if let sound { wave = await RecordingWave.read(sound) }
            waveRead = true
        }
        // A new interface language saves the piece and opens it again here (InterfaceLanguage).
        .handsOver(piece: piece.id) { await handOverForLanguage() }
        .onDisappear {
            sources.reopen = nil
            // Opened again in its place (its notes heard, a new language), the piece was saved and closed already.
            guard !ClosedPieces.take(piece.id) else {
                sources.handedAway()
                return
            }
            sources.leave(piece.file)
            save()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { save() }
        }
    }

    /// The recording's name, as Sources shows it.
    private var title: String {
        piece.recording.flatMap { sources.layers.original($0)?.shown } ?? piece.title
    }

    /// The waveform, while it is read a turning wheel, and a line when the sound is not on this iPad or the iPad cannot
    /// read it.
    @ViewBuilder private var waveArea: some View {
        if let wave, let sound {
            RecordingWaveView(wave: wave, url: sound, text: text)
        } else if waveRead || sound == nil {
            Text(text[sound == nil ? "sources.sheet.soundNotHere" : "recording.unreadable"])
                .dsType(.label)
                .foregroundStyle(Color.ds("ink-2"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The bottom shelf's content: the recording's player in the middle, without a capsule of its own (the shelf is its
    /// surface); the shelf stays without the sound on this iPad, so the strips are those of every view.
    private var shelf: some View {
        ZStack {
            if let sound {
                RecordingViewCapsule(url: sound, title: title, text: text)
            }
        }
    }

    /// The score's bar: Back and the title, which opens the Contents, then More with Sources, where the recording is
    /// recognised: the places the notes' bar gives them (VIEW-04).
    private func bar(width: CGFloat) -> some View {
        TopBar(width: width, pages: nil) {
            BarLeading(title: piece.title, contentsOpen: $contentsOpen, text: text) { dismiss() }
                .popover(isPresented: $contentsOpen) {
                    Text(text["recording.noContents"])
                        .dsType(.caption)
                        .foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CGFloat.ds("s-4"))
                        .frame(width: ScoreScreen.contentsWidth, alignment: .leading)
                        .background(Color.ds("surface"))
                }
        } actions: {
            more
        } compact: {
            more
        }
    }

    /// More, at the bar's end as on the notes: Sources (E-bar-4).
    private var more: some View {
        Button {
            moreOpen.toggle()
        } label: {
            BarIcon(name: "more")
        }
        .buttonStyle(BarActionStyle(on: moreOpen))
        .accessibilityLabel(text["bar.more"])
        .popover(isPresented: $moreOpen) {
            Button {
                moreOpen = false
                sourcesOpen = true
            } label: {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Icon(name: "mic")
                    Text(text["sources.title"])
                }
            }
            .buttonStyle(DSButtonStyle(kind: .quiet))
            .padding(CGFloat.ds("s-4"))
            .presentationCompactAdaptation(.popover)
        }
    }

    private func save() {
        guard let file = piece.file else { return }
        let id = piece.id
        BackgroundTime.run { try? await ProjectFiles.save(piece: id, to: file) }
    }

    /// The piece opened again in this screen's place as its project file now is: on its notes once they are heard
    /// (`SourcesController.keepRecognised`), or as it was after the toast's Undo.
    private func reopenHere() async {
        guard let reopen, !handingOver else { return }
        handingOver = true
        defer { handingOver = false }
        await reopen(.tick(0))
    }

    /// A new interface language (InterfaceLanguage): the piece saved and closed, to open again here; nil without a project
    /// file or while handed over already.
    private func handOverForLanguage() async -> InterfaceLanguage.Reopen? {
        guard let file = piece.file, !handingOver else { return nil }
        handingOver = true
        try? await ProjectFiles.save(piece: piece.id, to: file)
        await ClosedPieces.close(piece.id)
        return InterfaceLanguage.Reopen(file: file, landing: .tick(0))
    }
}
