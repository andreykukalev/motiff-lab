# Code map: iPad `Workspace/PolkaIntake/` (a recording that comes from outside)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaIntake`. Version 2.0, stage 2 (brief 4.1.13, 4.13.2, 6.5, 7.20–7.22; canvas
B-149, B-150, B-151, B-152; Andrei's answers 3 and 4 of 16 December): how a recording comes into the library besides
«Добавить пьесу»'s own file picker. A sound's file another app shares or «Файлы» opens with the app; the sound of a
video, of which only the stretch the musician marks is kept; a protected file refused in words; in the test build
alone, a download by a link; and the sound brought back for a recording that has none on this iPad. Built of the kit
([polka-kit](polka-kit.md)) and the library's dialog ([polka-library](polka-library.md)). Nothing leaves the iPad
here; the test build's download is the one exception, started only by the musician's press.

## Files

- The ways in: `MotiffLabApp`'s `onOpenURL` hands every file URL to `PolkaIntake.shared.arrived` (the app's document
  types are in `Config/Info.plist`: the sound and video formats B-150 names, as an alternate handler; MIDI is not
  among them); «Звук из видео» of «Добавить пьесу» (`PolkaLibraryWay.video`) calls `pickVideo`;
  `PolkaLibraryRoot` hosts the dialogs over whichever screen is on (`PolkaIntakeHost`) and passes `landing` to the
  piece screen ([polka-piece](polka-piece.md): `PolkaPieceScreen.landing`, shown once the materials are read).
- `PolkaIntake.swift`: `PolkaIntake`, the one owner of what is asked (`step`: `choosing` a place for a `Sound`,
  `video` with its session, `refused` with a `Why`; `byLink` only under `INTERNAL_TOOLS`), of `busy`, of `landing`
  (the recording a piece opens on) and of `pickingVideo`. `arrived(_:)` looks at the file (a video goes to its
  session; a sound is asked about at once, its length (`Sound.milliseconds`) nil until `RecordingIntake.check` in
  `looking` answers; `busy` meanwhile, so a second file is not taken, and `dismiss` gives the look up), marked
  `intake-choice` for the speed tests until the dialog is drawn; `picked(_:)` takes the system picker's video (`PickedVideo`);
  `refuse(video:_:)`; `takeSound(of:named:to:in:)` writes the stretch (`writing`, which «Отмена» stops,
  `stoppable`) and adds it; `add(_:to:in:)` is the one adding: a new piece by `RecordingPiece.make`, or to a piece of
  the library, opened first when it is not on the screen, by `RecordingIntake.add` (a file not written then is told
  as `Why.unsaved`, the recording being in the piece); whatever happens the sound's file is done with (`finish`: a
  copy iPadOS made and a folder made for it are removed). `dismiss` gives up what was asked and leaves nothing
  behind; `clearInbox`, as the app goes to the background, removes what iPadOS left in the Inbox that no dialog is
  about. `pieces(of:)`: only pieces with notes that are not read-only take a recording;
  `suggested(among:open:recent:)`: the piece on the screen, else the one opened last, else a new piece.
- `PolkaIntakeWhere.swift`: «Куда» as the dialogs draw it: `PolkaIntakeWhere` (the pieces, the target chosen or
  suggested), `PolkaIntakeTargetRows` (the two choices of B-149 and B-151, the piece in the chosen row's card), `PolkaIntakePieceField` (the piece as a
  field that opens the list), `PolkaIntakePieceList` (the pieces with the library's search, `LibraryShelf.apply`),
  `PolkaIntakeCard` (the file's plate). `PolkaIntakeWhere` and `PolkaIntakeWords` are on the main actor, as the
  library they read.
- `PolkaIntakeDialogs.swift`: `PolkaIntakeHost` (the dialog by `step`, and the system's picker of videos, which asks
  for no access to «Фото»), `PolkaIntakeSoundDialog` (B-149), `PolkaIntakeButtons`, `PolkaIntakeRefusedDialog`
  (B-150, for a sound and for a video), `PolkaIntakeWords` (`detail`, `refusal`: a title, what happened, what to do;
  a sound's refusal in the shared `PolkaSoundRefusal`, [polka-shared](polka-shared.md)).
- `PolkaVideoSoundDialog.swift`: «Звук из видео» (B-152): `PolkaVideoSoundDialog` («Куда» in its foot, beside the buttons), `PolkaVideoSoundWave` (the whole
  sound in one row with the stretch as a place, the red cursor and the times, drawn by `PolkaWaveMarks` of
  [polka-recording](polka-recording.md) and written at `RecordingWaveRows`' steps; one VoiceOver element, the handles
  over it),
  `PolkaVideoSoundHandle` (the ring, `PolkaEdgeKnob` of [polka-recording](polka-recording.md), dragged; each
  edge adjustable for VoiceOver),
  `PolkaVideoSoundControls` (Play, «Начало здесь», «Конец здесь», the stretch in words, «Взять всё»).
- Outside the folder: `Workspace/VideoSoundSession.swift` (it counts time, and the folder holds no number but 0, 1
  and 2): one video's sound while its dialog is open: `state`, `facts`, the `wave` as it is read (the first of it
  ends the mark `video.first-wave`), the `stretch` (the whole sound until one is marked; `moveEdge`, `markEdge`,
  `takeAll`), listening with an `AVPlayer` given the sound alone, `take(named:)`, `close` (once: the sound
  stops, the copy the system made, of «Фото» or in the Inbox, is removed; called by `PolkaIntake.step` as it leaves the
  session, never by the dialog). In [import](import.md): `RecordingIntake.swift` (what a file is, `isProtected`, `check`,
  `add` to the piece open in music-core by `OriginalSounds.add`, then the file written, `restore`, free space, the
  Inbox copy and `clearInbox`), `VideoSound.swift` (`facts`, `levels` and the pure `Levels`, `soundOnly`, `extract`
  of a stretch as .m4a, stopped with its task, `isOutOfSpace`), `PickedVideo.swift`
  (the picker's video copied to a temporary folder).
- The test build (`MOTIFF_INTERNAL=YES`, `src/ipad/App/project.internal.yml`): `src/ipad/Internal/PolkaLinkDialog.swift`
  (`PolkaLinkRow` in «Добавить пьесу», `PolkaLinkDialog`, B-151, YouTube only, and its words in Swift,
  `PolkaLinkWords`) and `YouTubeAudio.swift`; the app's Swift names them only inside `#if INTERNAL_TOOLS`
  (`PolkaIntake`, `PolkaIntakeHost`, `PolkaLibraryAddDialog`), and `tests/shared/ipad-internal-build.test.mjs` proves
  that the default build has no trace.

## State and its owner

- What is asked, whether an adding runs, the recording to land on: `PolkaIntake` (`shared`; the root observes it).
- The video's stretch, wave and place: `VideoSoundSession`, owned by the `step` that shows it, which closes it as it
  is left (`step`'s `didSet`).
- Where the recording goes while a dialog is open: the dialog's own `chosen` (nil: the suggestion).
- The recording on the screen: still `PolkaPieceMaterials.shown`; `landing` only asks for it once.

## Tests

`tests/ipad/MotiffLabTests`: `RecordingIntakeTests`, `VideoSoundTests`, `VideoSoundSessionTests`, `PolkaIntakeTests`
(with `IntakeTestSupport` and the two tiny videos `video-with-sound.mp4`, `video-without-sound.mp4`); the walk
`tests/ipad/MotiffLabScreens/PolkaIntakeUITests.swift` (`-ml-screens-incoming sound|protected|video`,
`RecordingSeed.arrive`); the speed journeys `testIncomingSoundToItsChoice` (`SpeedMore.swift`; `-ml-screens-incoming asked`: the
sound comes to an app that runs, each time the test asks by a Darwin notification) and `testVideoSoundToItsFirstWave`
(`SpeedUITests`); `tests/shared/ipad-internal-build.test.mjs`; `tests/ipad/Internal/YouTubeAudioTests.swift` (test
build only).
