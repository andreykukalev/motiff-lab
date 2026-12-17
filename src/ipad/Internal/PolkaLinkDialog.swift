import SwiftUI

/// «Добавить по ссылке» of the test build (canvas B-151; brief 4.1.13; Andrei's answer 3 of 16 December: YouTube
/// alone, and the dialog says so). This file, its words and the download it starts (YouTubeAudio) are compiled only
/// with `MOTIFF_INTERNAL=YES` (project.internal.yml): a build for the App Store has nothing of them, and the words
/// are kept here, not among the interface's texts the app carries (tests/shared/ipad-internal-build.test.mjs).
/// The words of «По ссылке», in the interface's language.
struct PolkaLinkWords {
    let russian: Bool

    init(_ text: UIText) {
        russian = text.language == "ru"
    }

    private func word(_ ru: String, _ en: String) -> String {
        russian ? ru : en
    }

    var title: String { word("Добавить по ссылке", "Add by a link") }
    var rowLine: String { word("Звук видео с YouTube. Только тестовая сборка.", "The sound of a YouTube video. Test build only.") }
    var testOnly: String { word("Только тестовая сборка", "Test build only") }
    var link: String { word("Ссылка", "Link") }
    var clear: String { word("Очистить ссылку", "Clear the link") }
    var kept: String { word("YouTube · сохранится только звук, копией на этом iPad", "YouTube · only the sound is kept, as a copy on this iPad") }
    var notLink: String { word("Это не ссылка на видео YouTube.", "This is not a link to a YouTube video.") }
    var newPieceLine: String { word("Пьеса только из записи", "A piece of the recording alone") }
    var note: String {
        word("Только YouTube. В версии для App Store этой возможности нет: там запись добавляют файлом или через «Поделиться».",
             "YouTube only. The App Store version has no such way: there a recording is added as a file or through Share.")
    }
    var download: String { word("Загрузить", "Download") }
    var downloading: String { word("Загружается…", "Downloading…") }
    var needsLink: String { word("Вставьте ссылку на видео YouTube", "Paste a link to a YouTube video") }

    /// Why a link gave no sound: what happened and what to do.
    func failure(_ failure: YouTubeAudio.Failure) -> String {
        switch failure {
        case .notLink:
            return notLink
        case .noSound:
            return word("В этом видео не нашлось звука, который можно взять. Попробуйте другое видео.",
                        "This video has no sound that can be taken. Try another video.")
        case .failed(let said):
            let what = word("Звук не загрузился.", "The sound was not downloaded.")
            let todo = word("Проверьте связь и попробуйте ещё раз.", "Check the connection and try again.")
            return [what, said, todo].compactMap { $0 }.joined(separator: " ")
        }
    }
}

/// The row of «Добавить пьесу» that opens «Добавить по ссылке» (test build only).
struct PolkaLinkRow: View {
    let action: () -> Void

    var body: some View {
        let words = PolkaLinkWords(UIText.current)
        PolkaLibraryWayRow(icon: .globe, title: words.title, line: words.rowLine, action: action)
            .accessibilityIdentifier("ml-link-row")
    }
}

/// The dialog (canvas B-151): the link's field with «Очистить ссылку», what will be kept once the link is one to a
/// YouTube video, «Куда» as a recording's (PolkaIntakeTargetRows), the note that this is YouTube alone and not in the
/// App Store's version, «Отмена» and «Загрузить». The download is started only by the musician's press; the video's
/// sound alone is written on this iPad, then added as any recording (`PolkaIntake.add`), and the piece opens on it.
/// A link that gave no sound is said under the field, with what to do. The canvas shows the video's length before
/// the download; it is not read here before the musician asks for the download (track note claude-v20-s2-intake).
struct PolkaLinkDialog: View {
    @ObservedObject var intake: PolkaIntake
    @ObservedObject var library: LibraryModel
    @State private var link = ""
    @State private var chosen: PolkaIntake.Target?
    @State private var picking = false
    @State private var failed: YouTubeAudio.Failure?
    @FocusState private var focused: Bool

    private var isVideo: Bool { YouTubeAudio.videoLink(link) != nil }

    var body: some View {
        let text = UIText.of(library.language)
        let words = PolkaLinkWords(text)
        let place = PolkaIntakeWhere(library: library, chosen: chosen)
        PolkaLibraryDialog(title: picking ? text["polkaIntake.piece.choose"] : words.title, width: PolkaMeasure.dialogNarrowWidth,
                           close: intake.dismiss) {
            Text(words.testOnly).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        } content: {
            if picking {
                PolkaIntakePieceList(place: place, text: text) { target in
                    chosen = target
                    picking = false
                }
            } else {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    field(words)
                    PolkaIntakeTargetRows(place: place, text: text, newPieceLine: words.newPieceLine,
                                          choose: { chosen = $0 }, pick: { picking = true })
                    Text(words.note).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } footer: {
            PolkaLibraryDialogButtons {
                if picking {
                    Button(text["polkaIntake.piece.back"]) { picking = false }.buttonStyle(.polka(.normal))
                } else {
                    PolkaIntakeButtons(target: place.target, busy: intake.busy, text: text,
                                       action: intake.busy ? words.downloading : words.download,
                                       unavailable: isVideo ? nil : words.needsLink, cancel: intake.dismiss) {
                        Task { await download(to: place.target) }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-link")
        .onAppear { focused = true }
    }

    private func field(_ words: PolkaLinkWords) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(words.link).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
            HStack(spacing: PolkaSpace.sm) {
                TextField(words.link, text: $link)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focused)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityLabel(words.link)
                    .accessibilityIdentifier("ml-link-field")
                if !link.isEmpty {
                    Button {
                        link = ""
                        failed = nil
                    } label: {
                        PolkaIcon(.x, size: PolkaMeasure.iconSmall).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    }
                    .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.sm))
                    .accessibilityLabel(words.clear)
                }
            }
            .padding(.leading, PolkaSpace.md)
            .polkaLibraryField(focused: focused)
            if let line = line(words) {
                Text(line).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("ml-link-line")
            }
        }
        .onChange(of: link) { _, _ in failed = nil }
    }

    /// Under the field: why the last download gave nothing, else what will be kept of a link to a video, else that
    /// what is typed is no such link; nothing while the field is empty.
    private func line(_ words: PolkaLinkWords) -> String? {
        if let failed { return words.failure(failed) }
        if link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
        return isVideo ? words.kept : words.notLink
    }

    /// «Загрузить»: the video's sound written into a folder of its own under the temporary folder (YouTubeAudio), then
    /// added where the musician chose; the folder is removed with the adding (`PolkaIntake.add`).
    private func download(to target: PolkaIntake.Target) async {
        guard !intake.busy, isVideo else { return }
        focused = false
        intake.downloading(true)
        let result = await YouTubeAudio.sound(link)
        intake.downloading(false)
        switch result {
        case .success(let sound):
            let taken = PolkaIntake.Sound(url: sound, name: sound.lastPathComponent, milliseconds: 0, origin: .byLink,
                                          temporary: sound.deletingLastPathComponent())
            await intake.add(taken, to: target, in: library)
        case .failure(let failure):
            failed = failure
            UIAccessibility.post(notification: .announcement, argument: PolkaLinkWords(UIText.of(library.language)).failure(failure))
        }
    }
}
