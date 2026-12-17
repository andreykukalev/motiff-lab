import PhotosUI
import SwiftUI

/// What the intake asks over whichever screen is on (the library's root hosts it): where a recording that came goes
/// (B-149), the stretch of a video's sound (B-152), why a file or video cannot be taken (B-150), and the system's
/// picker of videos, which asks for no access to «Фото». In the test build also «Добавить по ссылке» (B-151), whose
/// dialog and words are only in that build.
struct PolkaIntakeHost: ViewModifier {
    @ObservedObject var intake: PolkaIntake
    @ObservedObject var library: LibraryModel
    @State private var video: PhotosPickerItem?

    func body(content: Content) -> some View {
        content
            // The screen under a dialog is out of VoiceOver's reach: the dialog is modal (kit rules, «Области»), and the
            // dialog's own `isModal` covers only its siblings, not the screen it is laid over here.
            .accessibilityHidden(intake.step != nil)
            .overlay { dialog }
            .photosPicker(isPresented: $intake.pickingVideo, selection: $video, matching: .videos, preferredItemEncoding: .current)
            .onChange(of: video) { _, picked in
                guard picked != nil else { return }
                intake.picked(picked)
                video = nil
            }
    }

    @ViewBuilder private var dialog: some View {
        let text = UIText.of(library.language)
        switch intake.step {
        case .choosing(let sound):
            PolkaIntakeSoundDialog(sound: sound, intake: intake, library: library, text: text).id(sound.id)
        case .video(let session):
            PolkaVideoSoundDialog(session: session, intake: intake, library: library, text: text).id(ObjectIdentifier(session))
        case .refused(let refused):
            PolkaIntakeRefusedDialog(refused: refused, text: text, close: intake.dismiss)
        #if INTERNAL_TOOLS
        case .byLink:
            PolkaLinkDialog(intake: intake, library: library)
        #endif
        case nil:
            EmptyView()
        }
    }
}

/// «Добавить запись» (canvas B-149): a recording came from another app or from «Файлы». Its name, length and where
/// it came from, then «Куда»: to a piece of the library, chosen under it, or as a new piece that is only the
/// recording; «Отмена» leaves nothing behind, the main button adds it and the piece opens on the recording.
struct PolkaIntakeSoundDialog: View {
    let sound: PolkaIntake.Sound
    @ObservedObject var intake: PolkaIntake
    @ObservedObject var library: LibraryModel
    let text: UIText
    @State private var chosen: PolkaIntake.Target?
    @State private var picking = false

    var body: some View {
        let place = PolkaIntakeWhere(library: library, chosen: chosen)
        PolkaLibraryDialog(title: text[picking ? "polkaIntake.piece.choose" : "polkaIntake.title"], width: PolkaMeasure.dialogNarrowWidth,
                           close: intake.dismiss) {
            EmptyView()
        } content: {
            if picking {
                PolkaIntakePieceList(place: place, text: text) { target in
                    chosen = target
                    picking = false
                }
            } else {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaIntakeCard(name: sound.name, detail: PolkaIntakeWords.detail(of: sound, text))
                    PolkaIntakeTargetRows(place: place, text: text, choose: { chosen = $0 }, pick: { picking = true })
                }
            }
        } footer: {
            PolkaLibraryDialogButtons {
                if picking {
                    Button(text["polkaIntake.piece.back"]) { picking = false }.buttonStyle(.polka(.normal))
                } else {
                    PolkaIntakeButtons(target: place.target, busy: intake.busy, text: text, cancel: intake.dismiss) {
                        Task { await intake.add(sound, to: place.target, in: library) }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-intake")
    }
}

/// A recording's dialog's two buttons: «Отмена» and the adding, named by where the recording goes («Добавить к
/// пьесе», «Добавить новой пьесой»); while it is being added both wait and the main one says so, but «Отмена» stays
/// for what it can stop (`stoppable`: a video's stretch being written).
struct PolkaIntakeButtons: View {
    let target: PolkaIntake.Target
    let busy: Bool
    var stoppable = false
    let text: UIText
    /// The main button's words in place of the usual ones (B-151: «Загрузить», B-152: «Добавить звук участка»).
    var action: String?
    /// Why the adding cannot be asked for now; nil when it can.
    var unavailable: String?
    let cancel: () -> Void
    let add: () -> Void

    var body: some View {
        Button(text["polkaLibrary.cancel"], action: cancel).buttonStyle(.polka(.normal))
            .polkaUnavailable(busy && !stoppable ? text["polkaIntake.adding"] : nil)
        Button(busy ? text["polkaIntake.adding"] : action ?? text[target == .newPiece ? "polkaIntake.add.new" : "polkaIntake.add.toPiece"],
               action: add)
            .buttonStyle(.polka(.main))
            .polkaUnavailable(busy ? text["polkaIntake.adding"] : unavailable)
            .accessibilityIdentifier("ml-intake-add")
    }
}

/// «Эту запись открыть нельзя» (canvas B-150; brief 6.5; Andrei's answer 4 for a video): what happened, in the
/// file's name where it has one, then what will do instead, and «Понятно». Nothing of the file is kept by then. Also
/// a recording added whose piece's file could not be written now («Запись добавлена»).
struct PolkaIntakeRefusedDialog: View {
    let refused: PolkaIntake.Refused
    let text: UIText
    let close: () -> Void

    var body: some View {
        let words = PolkaIntakeWords.refusal(refused, text)
        PolkaLibraryDialog(title: words.title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            HStack(alignment: .top, spacing: PolkaSpace.md) {
                PolkaIcon(refused.why.icon, size: PolkaMeasure.iconLarge)
                    .foregroundStyle(PolkaColor.ink)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    Text(words.what).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    Text(words.todo).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        } footer: {
            PolkaLibraryDialogButtons {
                Button(text["polkaLibrary.notAdded.ok"], action: close).buttonStyle(.polka(.main))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-intake-refused")
        .onAppear { UIAccessibility.post(notification: .announcement, argument: words.what + " " + words.todo) }
    }
}

extension PolkaIntake.Why {
    /// The lock by the file's protection, the kit's «нет данных» by what could not be read or made, «i» by a recording
    /// added whose file was not written now.
    var icon: PolkaIconName {
        switch self {
        case .sound(.protected), .video(.protected): .lock
        case .unsaved: .info
        default: .nodata
        }
    }
}

/// The intake's words (Russian from the canvas where it has them; brief 6.5: what happened and what to do). On the
/// main actor, as the library's dialog whose words it shares (`PolkaLibraryNotAddedDialog.words`).
@MainActor
enum PolkaIntakeWords {
    /// Under a sound's name (B-149): «2:07 · из «Файлов» · копия останется на этом iPad».
    static func detail(of sound: PolkaIntake.Sound, _ text: UIText) -> String {
        let from: String? = switch sound.origin {
        case .files: text["polkaIntake.from.files"]
        case .shared: text["polkaIntake.from.shared"]
        default: nil
        }
        return ([SourceLayers.duration(sound.milliseconds)] + (from.map { [$0] } ?? []) + [text["polkaIntake.keptHere"]]).joined(separator: " · ")
    }

    /// A refusal's title, what happened and what will do instead.
    static func refusal(_ refused: PolkaIntake.Refused, _ text: UIText) -> (title: String, what: String, todo: String) {
        let name = refused.name ?? ""
        switch refused.why {
        case .sound(.protected):
            return (text["polkaIntake.refused.title"], text.format("polkaIntake.protected", name), text["polkaIntake.protected.advice"])
        case .sound(.noSpace):
            return (text["polkaIntake.refused.title"], text["polkaIntake.noSpace"], text["polkaIntake.noSpace.advice"])
        case .sound:
            return (text["polkaIntake.refused.title"], text.format("polkaIntake.unreadable", name), text["polkaIntake.unreadable.advice"])
        case .video(.protected):
            return (text["polkaIntake.video.refused.title"], text["polkaIntake.video.protected"], text["polkaIntake.video.advice"])
        case .video(.noSound):
            return (text["polkaIntake.video.refused.title"], text["polkaIntake.video.noSound"], text["polkaIntake.video.noSound.advice"])
        case .video(.noSpace):
            return (text["polkaIntake.video.refused.title"], text["polkaIntake.noSpace"], text["polkaIntake.noSpace.advice"])
        case .video(.unreadable):
            return (text["polkaIntake.video.refused.title"], text["polkaIntake.video.unreadable"], text["polkaIntake.video.advice"])
        case .notAdded(let reason):
            let (what, todo) = PolkaLibraryNotAddedDialog.words(reason, text)
            return (text["polkaIntake.notAdded.title"], what, todo)
        case .unsaved:
            return (text["polkaIntake.unsaved.title"], text["polkaIntake.unsaved"], text["polkaIntake.unsaved.advice"])
        }
    }

    /// A refusal in one line, for a notice (the recording's screen, a sound's file not taken for a recording).
    static func line(_ refusal: RecordingIntake.Refusal, name: String, _ text: UIText) -> String {
        let words = Self.refusal(PolkaIntake.Refused(name: name, why: .sound(refusal)), text)
        return words.what + " " + words.todo
    }
}
