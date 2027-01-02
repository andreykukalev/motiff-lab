# Code map: the iPad app (`src/ipad/App`), index

SwiftUI over the one C# music-core (NativeAOT framework, `src/ipad/Core`). The app's Swift is in feature folders under
`src/ipad/App/MotiffLab` (blueprint v0.7, section 5.2; step B1). `project.yml` compiles every file below that folder, so a
new file needs no project edit. `Account.json` and the asset catalogues (`AppIcon.xcassets`, `PolkaIcons.xcassets`, written by `node tools/polka/build.mjs`
from `design/polka/icons`) stay at its top. A folder's own interface texts are `<Folder>/Words/<Folder>.{en,ru}.json`, Workspace's one pair a screen (`PolkaPiece`, `PolkaLibrary`…);
what the pages or several folders say is in `src/shared/wwwroot/i18n` (`UIText`, `platform.md`). The score and the roll
are the shared TS modules in a WKWebView (`Web/score.html` over `src/shared/Scripts/score/ipad-page`; `src/shared/Scripts/score`,
`roll`, `selection`: `score.md`, `roll.md`, `selection.md`).
Version 2.0's interface is the kit «Полка» (`Platform/Polka`) and its screens in `Workspace/`: the library
(`PolkaLibrary`, the app's root), a file that comes in (`PolkaIntake`), the notes' screen (`PolkaPiece`), the recording's
(`PolkaRecording`) and what they share (`PolkaShared`), each a folder of its own for the `dependencies` check, using only
those after it in that line; every other folder is the kept
layer (`docs/v20-kept-layer.md`): models, controllers and calls with no view, some waiting for the stage that shows them.
Tests: `tests/ipad/MotiffLabTests` (XCTest, run by the `iPad` workflow on macOS, not CI), with the UX baseline's cases
in `tests/ipad/Baseline` (the same test target; changed only with Andrei's label).

Each folder has one map with four headings: its files; the contract others may rely on; the state it owns; the baseline
entries that protect it (the UX baseline, `docs/ux-baseline.md`, by its area ids, and the quality ratchet,
`tools/quality/baseline.json`).

| Folder | Map | Holds |
| --- | --- | --- |
| `Platform/` | [platform](ipad/platform.md) ([the kit «Полка»](ipad/polka-kit.md)) | music-core's port, the score page's port, the kit «Полка»'s tokens and components, words, project files, device settings, the Debug probe |
| `Workspace/` | [workspace](ipad/workspace.md) ([the piece screen of «Полка»](ipad/polka-piece.md), [the draft's sheet](ipad/polka-draft.md), [the recording's screen](ipad/polka-recording.md), [the library of «Полка»](ipad/polka-library.md), [a file that comes in](ipad/polka-intake.md), [what the screens share](ipad/polka-shared.md), [screen](ipad/workspace-screen.md), [controller](ipad/workspace-controller.md), [drafts](ipad/workspace-drafts.md), [paging](ipad/workspace-paging.md), [half page ahead](ipad/workspace-paging-ahead.md)) | the app, the screens of «Полка», the score's controller and the kept workspace parts |
| `Selection/` | [selection](ipad/selection.md) | the one selection, its tools and history, phrases |
| `Playback/` | [playback](ipad/playback.md) | the player, the engine, metronome, tempo and its ramp, places in turn |
| `Roll/` | [roll](ipad/roll.md) | the falling notes' web view and its controller |
| `Ink/` | [ink](ipad/ink.md) | the stylus, the pen, input rules, the modes |
| `Marks/` | [marks](ipad/marks.md) | marks, bookmarks, Check, «Мои правки» |
| `Sources/` | [sources](ipad/sources.md) | sources, versions, originals |
| `Pdf/` | [pdf](ipad/pdf.md) | the PDF's pages, paging, notes and parts (no screen until stage 6) |
| `Library/` | [library](ipad/library.md) | the library's model (open, switch, delete), its shelf's rules and playlists; its screen is `Workspace/PolkaLibrary` |
| `Import/` | [import](ipad/import.md) | folders, scans, photos, recordings, recognition (the library's «Добавить пьесу» calls them) |
| `Insights/` | [insights](ipad/insights.md) | Insights' controller and model, the piece's map (DNA), the harmony map, the circle of fifths |
| `Reference/` | [reference](ipad/reference.md) | the reference's data and lookup |
| `Assistant/` | [assistant](ipad/assistant.md) | the assistant's controller, relay, store and dictation |
| `Account/` | [account](ipad/account.md) | sign-in, environments, online copies and sync, the profile, the build's facts |

Which folder may use which (blueprint 5.2): `Platform` uses nothing above it; a feature uses `Platform` and, where the
blueprint's table says so, reads Selection; only `Workspace` knows several features. The `dependencies` check enforces
it (`IPAD_FOLDER_USES` in `tools/quality/dependencies.mjs`, `governance/quality/README.md`). The edges the app had when
the check came are `ipad-folder` entries of `tools/quality/baseline.json`, one per file and type named, which the
folders' maps do not repeat: `grep '"ipad-folder","file":"src/ipad/App/MotiffLab/<Folder>/' tools/quality/baseline.json`.

## The UI walk

`tests/ipad/MotiffLabScreens` (the `Screens` scheme; the `iPad` workflow's «Walk the screens» runs all of it but
`SwitchUITests` and `SpeedUITests`, in the parts of `tools/ipad/parts.mjs`; the speed step runs `SpeedUITests` alone):

- `Walk.swift` drives the app (launched with `WalkLaunch.swift`'s arguments) and reads the probe: `ScreensProbe.line()` (`Platform/ScreensHook.swift`, Debug only,
  under `-ml-screens`), one line `screen=… ready=… piece=… sel=a-b …` on the element `ml-screens-probe`; `press`, `pressRow`,
  `need`, `see`, `said(_:)` (words inside a longer label), `openFurElise()`, `openNotes(_:)`, `openFromMore(_:)`, `map`, `turnPage()`, `shot` (`ScreenPicture.swift`
  writes the file), `failed`; `Walk.picturesAsked()`
  skips a pictures-only test unless `SCREENS_DIR` is set. `-ml-screens-reset` empties the library and the settings
  before the launch, `-ml-screens-copies <n>` fills it with n copies of the example piece (`ScreensHook.fill`),
  `-ml-screens-recording` puts a piece that is only a recording of a tone in it and `-ml-screens-materials` the
  example's notes with that recording (`RecordingSeed`; `openNotesWithRecording()`, `chooseRecording()`),
  `-ml-screens-worked` «К Элизе» with its musician's own phrases, parts and names (`WorkedPieceSeed`),
  with `-ml-screens-takes` recordings of oneself at its phrases (`WorkedTakesSeed`);
  `-ml-screens-microphone` a take hears a tone, with nothing to allow (`WalkMicrophone`);
  `-ml-screens-pdf <n>` adds a PDF of n pages drawn by the app and opens it, as one picked in «Файлы» (`PdfSeed`), `-ml-screens-pdf-scan <n>` the same pages as pictures, `-ml-screens-pdf-file <path>` the PDF at that path,
  `-ml-screens-pdf-notes <n>` puts the example's notes with such a PDF beside them in the library, «Пьеса с PDF»; `-ml-screens-pdf-away <n>` a piece of a PDF of `n` pages that is not on the iPad;
  `-ml-screens-spoken` keeps VoiceOver's elements over the sheet without it, so a journey finds where to touch a bar;
  `-ml-screens-server <json>` signs a player in to an API pretended on the iPad (`Platform/ScreensServer`), whose answers
  a journey says with `PretendedServer.swift` from `tests/contracts/assistant-answers.json`: no request reaches a network.
- `WorkedPiece.swift`: the steps on that piece the journeys by a musician's task share (the arrows from phrase to phrase,
  a tool from «Инструменты», a switch of a panel, Play and Pause; `ScreensLook` the appearances):
  `PolkaPhrasesUITests.swift` phrases, parts, two phrases side by side, the place's panel, the pencil;
  `PolkaLabelsUITests.swift` a label on several places, its walk and its sign's menu; `PolkaToolsUITests.swift` falling
  notes, rhythm, chords in a loop, reading and fingers, hidden notes; `PolkaPracticeUITests.swift` the speed, the count
  before the music, the metronome, one's own recordings and the trace of the work; `PolkaOpeningUITests.swift` the piece
  opened as it was left and what «Повтор» offers with no place; `PolkaAcceptanceUITests.swift` Andrei's acceptance
  tests of milestone 04 that no other journey walks, with `Rounds.swift` (a place heard round by round through the
  probe), and of milestone 04a `PolkaPlaceInTheMiddleUITests.swift` (the shelf) and `PolkaPanelsAwayUITests.swift` (the
  panels put away, with `SheetPaper.swift`: where the empty paper is; the probe's `panels` says whether they are there);
  `PolkaPdfUITests.swift` a PDF without notes (#1132): its pages, the metronome, the panels put away, the page kept;
  `PolkaNotesScreenUITests.swift` the notes' screen with each of its panels in both orientations and both themes, pictures only, to set
  beside the canvas before a build;
  `PolkaBarsInLineUITests.swift` «Тактов в строке» in both orientations and a number that does not fit;
  `PolkaOtherSizesUITests.swift` the notes' screen on the smaller iPads, in a third of the screen, with the largest text
  and in English, pictures only, the app laid out in a part of its window (`-ml-screens-window`);
  `PolkaAssistantUITests.swift` the assistant from its first question to «Мои наблюдения» and
  `PolkaSettingsUITests.swift` the account and «ИИ», over the pretended API, `PolkaAccountUITests.swift` the account's button in «Ещё» and its windows. Light in landscape also asserts in the nightly walk; dark and portrait only for the pictures.
- `ScreensUITests.swift`: the journeys through stage 1's screens, each a `Journey(name:protects:…run:)` naming the UX
  baseline ids it protects (`return`, `turn`, `half-page`, `library-sections`), asserting by accessibility ids
  (`ml-notes`, `ml-shelf`, `ml-map`, `ml-panel`, `ml-library-sections`, `ml-library-list`) and the probe,
  each run once light and, for the pictures, dark.
- `PolkaGalleryUITests.swift` pictures the kit's gallery (`-ml-polka-gallery`), `PolkaPieceUITests.swift` the piece
  screen in both orientations, its shelf with the speed's popover, «Ещё» and sight-reading ([polka-piece](ipad/polka-piece.md)),
  `PolkaLibraryUITests.swift` the library in both orientations and themes ([polka-library](ipad/polka-library.md)),
  `PolkaRecordingUITests.swift` the recording's screen in both orientations: opened from the library, Play, a segment
  drawn, «Цикл», Pause and back; the scale and an edge by the keyboard, the five speeds, «Звук записи», and the
  notes and a recording of one piece changing places ([polka-recording](ipad/polka-recording.md)),
  `PolkaIntakeUITests.swift` a file that comes from another app: added to a piece or as a new one, a protected track
  refused, the stretch of a video's sound ([polka-intake](ipad/polka-intake.md)).
- The speed tests ([`../performance-baseline.md`](../performance-baseline.md), «2.0 stage 1»), only with `SPEED_TEST`:
  `Speed.swift` the harness (`Speed.signposts` measures the app's `PolkaSpeed` intervals through
  `XCTOSSignpostMetric`, `Speed.hitches` a scroll), `SpeedUITests.swift` the journeys; `tests/ipad/speed-hitches.awk`
  turns the log into the `SPEED` lines.

## Rules not to break

- No field takes the focus by itself. Dictation never leaves the device.
- Nothing in `src/ipad/App` changes analysis or variation data; drafts come from music-core and only the player accepts them.
- Every interface string in English and Russian; colours, sizes and timings are the kit's tokens by name.
