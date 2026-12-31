import Combine
import SwiftUI

/// The pieces open at once and their screens (instruction of 30 December, part 11): the piece the musician leaves for the library lies under
/// it as it stands, whichever it is; one of the stack left for another stays open aside (HeldPieces), and the next are made ready
/// (PiecesAhead). Here the library, the stack, the screens and their sound are told of one another, and a piece under the library in
/// silence gives its file to the sync and to the reading of notes. Built and kept by the root.
@MainActor
final class PolkaOpenPieces: ObservableObject {
    let ahead: PiecesAhead
    /// Sight-reading from one piece of the stack to the next.
    let sight: PolkaSightInTurn
    /// A piece's file was written as the piece was left, and the library is to be read and synced again: the root's.
    var saved: (URL) -> Void = { _ in }
    var left: () async -> Void = {}
    private let library: LibraryModel
    private let sound: PolkaLibrarySound
    private var held: HeldPieces { library.held }
    private var following: Set<AnyCancellable> = []

    init(library: LibraryModel, stack: LibraryStack, sound: PolkaLibrarySound) {
        (self.library, self.sound) = (library, sound)
        let ahead = PiecesAhead(library: library, stack: { stack.files }, mayWork: { !library.opening && !sound.sounds })
        self.ahead = ahead
        // Not a recording alone, nor a PDF still on its way here.
        sight = PolkaSightInTurn(library: library, rows: { stack.rows }) { file in
            let summary = library.summaries[file]
            return PolkaLibraryScreen.mayOpen(summary) && summary?.isRecordingOnly != true && !ahead.loading.contains(file)
        }
        library.held.stays = { stack.holds($0) }
        library.held.quiets = { [weak self] in await self?.quiet() }
        library.held.again = { sound.comeBack() }
        library.held.ahead = { await ahead.take($0) }
        sound.ended = { [weak self] _ in self?.lies() }
        sound.mayComeBack = { [weak self] in self?.comesBack() ?? true }
        FirstSheets.shared.moved = { ahead.changed() }
        follow(stack)
    }

    private func follow(_ stack: LibraryStack) {
        let main = DispatchQueue.main
        stack.$stack.dropFirst().debounce(for: .seconds(HeldPieces.staysAfter), scheduler: main).sink { [weak self] _ in self?.then { await $0.held.closeThoseOut() } }.store(in: &following)
        library.$entries.dropFirst().receive(on: main).sink { [weak self] _ in self?.then { await $0.closeChanged() } }.store(in: &following)
        library.held.$left.receive(on: main).sink { [weak self] in self?.stay($0) }.store(in: &following)
        Publishers.Merge4(stack.$stack.map { _ in }, library.$entries.map { _ in }, library.$piece.map { $0?.id }.removeDuplicates().map { _ in },
                          PageViewModel.shared.$settings.map { _ in })
            .receive(on: main).sink { [weak self] in self?.ahead.changed() }.store(in: &following)
        NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification).receive(on: main)
            .sink { [weak self] _ in self?.givesMemoryBack() }.store(in: &following)
    }

    /// Another piece was asked for whose PDF is not here: the piece under the library is quiet too, and lies there as any silent one.
    func givesWay() {
        Task {
            await quiet()
            lies()
        }
    }

    private func quiet() async {
        sound.goesAside()
        await HeldPieces.silence { sound.sounds }
    }

    /// The pieces aside are these, the one left last at the end: its card is read again as its file has it.
    private func stay(_ aside: [OpenPiece]) {
        sound.screens.sleep(aside)
        if let file = aside.last?.file { saved(file) }
    }

    /// «Библиотека»: the library goes over `piece`, which stays as it is, its sound and a take going on. A piece whose screen never came is let go.
    func leave(_ piece: OpenPiece) {
        guard sound.goesUnder(piece) else { return library.piece = nil }
        Task {
            await PieceFileKeeper.shared.settled(piece.id)
            // Written with nothing changed too: the file says when the piece was opened last («По дате открытия»).
            if let file = piece.file, (try? await ProjectFiles.save(piece: piece.id, to: file)) != nil { saved(file) }
            if !sound.isHeard { await letsGo(piece) }
            await left()
        }
    }

    /// The piece under the library fell silent, by itself, by the strip's pause or as its take ended: its row is read again and its file synced.
    private func lies() {
        guard let piece = library.piece, sound.holds(piece) else { return }
        Task {
            guard await letsGo(piece) else { return }
            if let file = piece.file { saved(file) }
            await left()
        }
    }

    @discardableResult
    private func letsGo(_ piece: OpenPiece) async -> Bool {
        await held.frees(piece) { [sound] in sound.holds(piece) && !sound.isHeard }
    }

    /// The piece under the library is asked for: as it stands, or opened anew where somebody else wrote its file since.
    private func comesBack() -> Bool {
        guard let piece = library.piece, let file = piece.file, !held.takes(piece) else { return true }
        PolkaSpeed.beginOpening()
        Task { await library.openProject(file) }
        return false
    }

    /// The library was read again: a piece out of sight whose file is another by now, or in another library's folder, is closed.
    private func closeChanged() async {
        if let file = library.piece?.file, sound.holds(library.piece), !ProjectFiles.isInFolder(file) { await library.closeOpen() }
        await held.close(held.left.filter { $0.file.map { ProjectFiles.isInFolder($0) } != true })
        if await held.closeChanged(under: library.piece) { await library.closeOpen() }
    }

    private func givesMemoryBack() {
        sound.screens.sleep(held.left, awake: 0)
        ahead.letGo()
    }

    private func then(_ work: @escaping (PolkaOpenPieces) async -> Void) {
        Task { await work(self) }
    }
}

/// The screens of the pieces open, each `aside` but the one shown: a screen stays the same view from one place to the other, so all on it is
/// as it was.
struct PolkaOpenScreens<Screen: View>: View {
    @ObservedObject var held: HeldPieces
    let shown: OpenPiece?
    @ViewBuilder let screen: (OpenPiece, _ aside: Bool) -> Screen

    var body: some View {
        // In the order they were opened, whichever shows: a view moved among the others would leave the window for a moment.
        ForEach((held.left.filter { $0.id != shown?.id } + [shown].compactMap { $0 }).sorted { $0.id < $1.id }) { piece in
            screen(piece, piece.id != shown?.id)
        }
    }
}
