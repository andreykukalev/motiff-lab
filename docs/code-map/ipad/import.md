# Code map: iPad `Import/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `AddPiece`, `ImportWords`, `InternalWords`, `PdfScreenReading`, `ProTag`, `UnreadPagesRetry` (`.swift`) are gone
with it. What is said of them is history; the kept files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Import`.

## Files

`AddPiece`, `DocumentCamera`, `FolderFoundSheet`, `FolderImport`, `FolderPlan`, `FolderReview`, `FolderScan`,
`ImportBanner`, `ImportFolders`, `ImportJob`, `ImportWords`, `PartHearing`, `PdfReader`, `PhotoCapture`, `PhotoPages`, `PhotoReading`,
`PhotoReadingPanel`, `PhotoReadings`, `PhotoReview`, `PhotoReviewScreen`, `ProTag`, `Recognition`, `RecognitionViews`,
`Recording`, `RecordingPiece`, `Scan`, `ScanCrops`, `ScanJobs`, `ScanMarkedPages`, `ScanPageAgain`, `ScanPanels`,
`ScanParts`, `ScanProgressBar`, `UnreadPagesRetry`, `VectorPages` (`.swift`).

- `PdfReader.swift` (#1133; canvas PD-15, PD-16): `PdfReader`, a PDF piece's notes read on the iPad page by page
  (`document.vector`) from a copy of the PDF open in music-core as a piece of its own; `PdfPagesRead`, what the pages said
  so far (`next`, `read`, `unread`, `blank`, `check`) and `document.read` for them. `Platform/PdfCheck.swift`: `PdfCheck`, music-core's verdict on the whole PDF, in the last page's answer. `PdfReader(withMusic: false)` reads the pages for the check alone (`Workspace/PdfChecks.swift`). Used by
  `Workspace/PdfNotesReading.swift` ([`polka-piece.md`](polka-piece.md)). Tests: `PdfNotesReadingTests`.

- v2.0 stage 0 (`docs/v20-kept-layer.md`): the scan, the batch and the photos keep no words or views. `ScanProblem` is a
  typed code (the server's or music-core's words stay `.server`; a page's problem is `on(page:)`), `ScanJobs.jobPlan`,
  `ScanMarkedPages.Plan.here` and `ScanPageAgain.Outcome.why` give values, `RecordingPiece` and `PhotoPiece` tell a typed
  `Failure` and take the language. The old interface's words are `ImportWords.swift` (`ScanProblem.text`, the old
  `onPage`, `read(…text:)`, `make(…text:)`, `jobPlanLine`, `hereLine`, `ScanProgress`'s lines, `PageWarning.text`,
  `PhotoReadings`' lines); the batch's stored reasons come from `RecognitionWords`, which `RecognitionLayer` hands in
  as `RecognitionQueue.words` (`UIText` conforms there). Views split out: `ScanPanels` (`ScanPanel`, `ReadNotesPanel`),
  `ScanProgressBar` (`ScanFeed`, `ProgressSegments`), `UnreadPagesRetry`, `DocumentCamera`, `PhotoReviewScreen`,
  `PhotoReadingPanel` (`PhotoPagesCheck`). Still mixed: `PhotoReader`
  (`PhotoReading.swift`), `AddPiece`, `FolderImport`, `Recording`.

- `ScanJobAnswer.swift`: what one request on a scan job came to, whether it may be asked again, and its body or the reason.
- `ScanJobs.swift` (v1.3, the engine choice «Четыре движка», `ScanServer.allEngines`, the default since the 1.3 hotfix; decision record 0035 section 6): `ScanHealth` (`/health`'s
  seconds a page and queue, the estimate), `ScanJobPlan` (the pages the vector reader read here and those for the server,
  the line before sending), `ScanJobStatus`, `ScanJobRecord`; `ScanServer.takesJobs` (`/health` before a job, waited for up
  to `wakeSeconds`, 120 s, as the hosted server wakes from zero; «Сервер распознавания просыпается…»
  after `ScanJobs.wakingAfter`, `ScanJobStatus.beforeSending`, "sending" once it answers; no answer is the problem, not a fall back to `/recognise`); `ScanServer.readByJob` (submit, ask every 2.5 s with a
  pause doubling to a minute after a miss: no answer, a 5xx or a 429; a 404 is a job gone; fetch once `ready`, merge by
  `scan.join` with readings and evidence, engines in `ScanJobs.engineOrder`, each page's report passed on), `submitJob`,
  `deleteJob`. Calls go through `ScanTarget` (`Scan.swift`), which signs for Motiff Lab's server and carries the
  `URLSession` (a stub's in `ScanJobsTests`); every file goes in `ScanServer.form` under a neutral name («score.pdf»,
  `neutralName`, v1.6 c-17b), never the player's. `ScanServer.recognise` uses a job with «Четыре движка» when the server takes jobs, else
  «Авто»'s way (`choseAuto`). The batch (`Recognition.swift`) keeps a piece's job in `recognition.json` (`RecognitionItem.job`,
  device state, not the project file), asks again after a relaunch for those pieces only (`restoreAndFollowJobs`; the
  others wait for «Продолжить»), fetches only once the piece is not open on screen,
  deletes the job once the notes are written, and keeps the pages no engine read (`unread`); the banner shows the job's
  pages and engines on a tap (`ScanJobDetail`) and «Повторить» for pieces that did not work.

- v1.8 с-1, с-2: the problem names the real cause. `ScanServer.sign` answers why a request to Motiff Lab's server is not
  signed (`ScanProblem(token:)`: `.signIn`, `.signInAgain`, `.offline`, `.signInUnavailable`); `Platform/Connection` tells
  no connection from a server that does not answer; `health` asks again through a gateway's 502–504 within `wakeSeconds`;
  `submitJob` (only while nothing reached the server, `ScanJobAnswer.reachedNothing`) and the result's fetch are sent
  again after a miss while `wanted` (`ScanJobs.mostMisses`); the state's asks hear «waking» while the server does not
  answer (`isWaking`). A batch stops at "signInAgain" with «Войти» (`RecognitionQueue.signInAgainThenResume`),
  "signInUnavailable" and "offline".
- v1.13 (plan item 4): the words point to where the player's own server is set, Settings · «О приложении» · «Для
  проверки» (`scan.whereAddress`; with no scan server, `UIText.noScanServer`, which Sources, Check and the library's
  batch say, out of Sources); Motiff Lab's server not answering is said without its address (`ScanServer.isOwn`: the
  address the player gave, else Motiff Lab's), and its lines no longer say it was chosen in Settings.

- `ScanPageAgain.swift` (v1.3 i-1b): «Повторить» on a piece's «стр. N не распознана» (`RecognitionTag`,
  `RecognitionQueue.retryUnread`): only those pages go as a new job (`ScanServer.readJob`, followed and resumed as any
  job), each read page put into the same notes at its place by `scan.insert` (`place(of:read:)`: after the PDF pages the
  notes have before it, kept as `RecognitionItem.read` at the first read; the file read again once the job is done), the bars to check carried to the new fingerprint (`keepReview`'s "was"); the file written
  (`RecognitionQueue.recognise(again:)`), then the job deleted; a page again unread keeps the line with «Повторить» and the reason (`RecognitionItem.reason`, «Не вставлено: …»).
- `ScanMarkedPages.swift` (v1.6 c-14b3): the pages of a PDF's notes with marks «что не так», and only those, read again
  for `scan.join`'s "replace": a page the vector reader reads stays on this iPad unless a bar of it is marked as read
  badly (`split`, E-scan-19), known before the player's yes (`plan`, `Plan.here`); the others go as one job of the
  whole file with its "pages" (`ScanServer.readJob`, the target asked only then) with their "bad" bars; a marked page no engine read fails the whole reading (E-scan-18). Run by `Workspace/ScoreMarkedReading`.

- v1.5 i-7 (the v1.4 plan's answer 9): a page no engine read is marked in the notes (`Workspace/ScoreUnreadPages.swift`:
  `UnreadPage`, from `RecognitionItem.read` and `check`'s "pageStarts", drawn by `Workspace/ScoreDoubts`; the
  list in Check with «Показать» and «Повторить» went with the old interface); the server's estimate before sending
  in the batch's consent (`ScanHealth.seconds(pieces:)`) and in Sources (`SourcesController.jobPlanLine`); photos of
  pages with «Четыре движка» go to the background recognition as a PDF does (`Workspace/PdfScreenReading.swift`), the job's page reports kept
  with the notes; the progress «страница 3 из 5 · около 1 мин 40 с» (`ScanProgress.secondsLeft`, `about(seconds:)`,
  `RecognitionTop.jobLine`).
- v1.5 r-2b: the batch writes a piece's notes only by `RecognitionQueue.write`, never into a piece deleted meanwhile
  (E-scan-8); `ScanProblem` says every problem in the interface's language (`.slow` for a server that answered late); a
  folder import names the piece's file by its title as music-core gives it (`FolderPlanning.confirm`'s title).
- `ScanCrops.swift` (v1.3 i-2, 0035 section 6): `ScanCrop` (a bar's evidence box on the server's turned image as a rect on the PDF page, and its turn), `ScanCrops.keepReview`, run by `readByJob` after `scan.join`: the Check bars' variants and crops cut from the PDF kept on this iPad (`ScanReviewStore`); nothing is sent. Tests: `ScanReviewTests`.

- `PhotoReview.swift`: the photos of pages put in order and made one PDF piece (`PhotoPiece.make(pdf:pages:title:language:)`,
  opened as "photos", saved, closed); since v1.1 (finding 29) «Открыть файл» on Add piece also takes a JPEG or PNG
  (`PhotoPiece.images`, `isImage`), made the same piece of one page by `PhotoPiece.make(image:language:)`, titled by its file
  name, and opened as the project file it was saved to.
- `AddPiece.swift`: the ways in (`AddPieceWay`: its icon, name, plain line and quieter line on what it takes; `openable`,
  ADD-01, read by the baseline's test), presented by one host, `addingPieces`
  (`AddPieceWays`: the file importers, each on a view of its own, the photos' review, a picture or recording made a piece,
  why not in an alert), chosen on «Добавить пьесу»'s menu (`AddPieceMenu`, the library's header and panel, the example
  last, then what the library hands it, «Начать с классики» since v1.17) or a card (`AddRoute`, the first-launch page); since v1.12 no sheet. «Из записи» (v1.1, finding 29) picks a recording and adds it as it is, free and on
  this iPad (`RecordingPiece.make`): nothing is heard or sent here, so the card has no Pro tag and no line on where the
  sound goes; that is said when it is recognised in Sources.
  In Andrei's own builds only (`src/ipad/App/project.internal.yml`, which `build-version.sh` includes with
  `MOTIFF_INTERNAL=YES`; Swift under `INTERNAL_TOOLS`): «Добавить по ссылке» of «Полка»
  ([polka-intake](polka-intake.md)), for which `src/ipad/Internal/YouTubeAudio.swift` (YouTubeKit) fetches a YouTube
  video's sound on the iPad into a temporary .m4a named by its title (`sound`, a typed `Failure`); tests
  `tests/ipad/Internal`. CI and any store build are made without it (App Review 5.2.3).
- `RecordingIntake.swift`, `VideoSound.swift`, `PickedVideo.swift` (2.0 stage 2, [polka-intake](polka-intake.md)): a
  recording that comes from outside. `RecordingIntake`: what a file is by its extension (`kind`), whether it is
  protected from copying (`isProtected`: `.m4p`, else AVFoundation's `hasProtectedContent`), `check` (its length or a
  `Refusal`: protected, no sound, unreadable, no space), `add(_:to:now:)` (one more original of the piece open in
  music-core by `OriginalSounds.add`, the one way Sources and the intake add one, then the file written: `Added`
  says whether it was), `restore` (the sound of a recording that has none here, kept under the same original), the
  Inbox copy iPadOS makes (`isInboxCopy`, `finished`, `clearInbox`). `VideoSound`: a video as what carries a sound: `facts`, `levels`
  (an `AVAssetReader` off the main thread, the levels so far handed over every 20 s of sound; `Levels` is the pure
  sum), `soundOnly` (a composition with no picture, for listening), `extract` (the stretch alone as .m4a through
  `AVAssetExportSession`, stopped when its task is cancelled; want of free space told apart, `isOutOfSpace`). `PickedVideo`: the system picker's video
  as a file in a temporary folder.
- `RecordingPiece.swift`: a new piece that is only the recording picked (`open` with "recording", "device": "ipad",
  its length; project file version 17): its sound kept by `OriginalSounds.keep`, saved by `ProjectFiles.saveNew` titled
  by the recording's name as music-core cleans it (`OpenPiece.title`, v1.13; a picture's `PhotoPiece` the same); no sound is kept for a piece not saved.
- `Recording.swift`: the sound read on the iPad a block at a time (`RecordingSound.read`, all of it or a stretch, and `levels(of:every:)`, which
  keeps only the levels, for the waveform: every 100 ms, or every 20 for the recording's screen, 2.0 stage 2); hearing a recording kept in the piece part by part (`RecordingHearing.hear` →
  `HeardRecording`, its `request`) for its Notes (`SourcesController.hearFields` adds "tempo": "live"); each part tells what it shares with the one before (`Part.overlap(after:)`, the header `Motiff-Overlap`, 0053);
  `RecordingChooser.blocker`, what hearing needs first, said in Sources. `ProTag.swift`: the plum «Pro» tag (out of
  `Recording.swift` in v2.0 stage 0).

- `MonthUsed.swift` (0053): a month of Pro with too little left, the scan server's 402 `limit` read and put in words (pages, or minutes of recordings, and the day there are more); for scans `ScanProblem.monthUsed`, for recordings `Transcriber.hear`.
- `RecordingTuning.swift` (1.34, #1451): how many cents a recording lies from A 440, from its clear tones; nil where they do not agree.
- `RecordingNotes/` (1.34, #1453; decision record 0049): the notes of a recording heard on the iPad, no screen yet.
  - `RecordingNotes`: the one thing a screen asks. `look(at:for:)` starts the hearing and says what comes first (`Asker`: the hints' segment, the keyboard's place, then the dots' view),
    `notes(in:)` the notes of a stretch (nil until it was heard), `rest()` when the screen leaves; `state`, `windows`, `pace`.
  - `RecordingNotesSource`: the engine's protocol, `RecordingNotesSources.current()` the engine the app uses (nil: none).
  - `HearingWindows`: 16 s windows in steps of 13 s, their order, and `joined`, the windows' notes as one list
    (`HeardSpan` → `HeardNote`). `RecordingNotesStore`: what was heard, kept in `Caches/RecordingNotes`, a line a window.
  - `WindowSound`: a window's sound at the engine's rate, by `RecordingSound.decode`.
  - `Transkun/`: `TranskunSource` (the actor that runs the two models), `TranskunSpectrum` (what the network takes),
    `TranskunPath` (its scores → a key's notes), `TranskunTouch` (how hard and exactly when), `TranskunAnswer` (a model's table
    of numbers). Models, licence and what is open about it: `tools/transkun/README.md`.
  - Tests: `HearingWindowsTests`, `RecordingNotesTests`, `TranskunNotesTests`, and `TranskunSourceTests`, the real models on
    the app's own piano (a slow suite).

## The contract others may rely on

`RecordingNotes` and `HeardNote`: what it gives is approximate and shown as such. The rest is not recorded yet.

## The state it owns

Not recorded yet.

## Baseline entries that protect it

UX baseline: `SCAN-01`. Quality ratchet: none.
