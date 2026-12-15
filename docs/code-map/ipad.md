# Code map: the iPad app (`src/ipad/App`), index

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `FirstRunJourneys`, `MapJourneys`, `PictureJourneys`, `ScoreJourneys`, `ScreensPdf`, `ScreensRecording`,
`SpeedJourneys`, `SpeedUITests`, `SwitchJourneys` (`.swift`) are gone with it. What is said of them is history; the kept
files' entries stand.

SwiftUI over the one C# music-core (NativeAOT framework, `src/ipad/Core`). The app's Swift is in feature folders under
`src/ipad/App/MotiffLab` (blueprint v0.7, section 5.2; step B1). `project.yml` compiles every file below that folder, so a
new file needs no project edit. `Account.json` and the asset catalogues (`AppIcon.xcassets`, `Icons.xcassets`, written by
`tools/icons/build.mjs`) stay at its top. A folder's own interface texts are `<Folder>/Words/<Folder>.{en,ru}.json`;
what the pages or several folders say is in `src/shared/wwwroot/i18n` (`UIText`, `platform.md`). The score and the roll
are the shared TS modules in a WKWebView (`Web/score.html` over `src/shared/Scripts/score/ipad-page`; `src/shared/Scripts/score`,
`roll`, `selection`: `score.md`, `roll.md`, `selection.md`).
Tests: `tests/ipad/MotiffLabTests` (XCTest, run by the `iPad` workflow on macOS, not CI), with the UX baseline's cases
in `tests/ipad/Baseline` (the same test target; changed only with Andrei's label). There too, the workspace's scenarios
(blueprint 5.3 step 3): `WorkspaceSession` takes a `ScoreWorkspace` over the real music-core and controllers through a
session as the view would (each render runs the reactions of the values that changed, in the view's order) and writes
what the controllers tell the two pages, the player's model and the panels; `WorkspaceScenarioTests` compares that
with `fixtures/workspace-*.txt` (a transcript that differs is printed whole in the test's log). The pages are recording
ones, put in `ScoreController.scorePage` and `RollController.page`, which are settable for that.

Each folder has one map with four headings: its files; the contract others may rely on; the state it owns; the baseline
entries that protect it (the UX baseline, `docs/ux-baseline.md`, by its area ids, and the quality ratchet,
`tools/quality/baseline.json`).

| Folder | Map | Holds |
| --- | --- | --- |
| `Platform/` | [platform](ipad/platform.md) ([the kit «Полка»](ipad/polka-kit.md)) | music-core's port, the score page's port, design tokens, the 2.0 kit's tokens and components, words, project files, the app |
| `Workspace/` | [workspace](ipad/workspace.md) ([the piece screen of «Полка»](ipad/polka-piece.md), [the library of «Полка»](ipad/polka-library.md), [screen](ipad/workspace-screen.md), [controller](ipad/workspace-controller.md), [drafts](ipad/workspace-drafts.md), [paging](ipad/workspace-paging.md), [half page ahead](ipad/workspace-paging-ahead.md)) | the score's screen and its controller |
| `Selection/` | [selection](ipad/selection.md) | the one selection, its tools and history, phrases |
| `Playback/` | [playback](ipad/playback.md) | the player, the engine, the pill's Play, metronome, tempo, Expand |
| `Roll/` | [roll](ipad/roll.md) | the piano roll in the drawer |
| `Ink/` | [ink](ipad/ink.md) | the stylus, the pen, input rules, the modes |
| `Marks/` | [marks](ipad/marks.md) | marks, bookmarks, Check, «Мои правки» |
| `Sources/` | [sources](ipad/sources.md) | sources, versions, originals |
| `Pdf/` | [pdf](ipad/pdf.md) | the PDF view, its notes, its parts |
| `Library/` | [library](ipad/library.md) | the library's model (open, switch, delete) and its shelf; its screen is in `Workspace/` |
| `Import/` | [import](ipad/import.md) | Add piece, folders, scans, photos, recordings, recognition |
| `Insights/` | [insights](ipad/insights.md) | Insights, the piece's map (DNA), the circle of fifths |
| `Reference/` | [reference](ipad/reference.md) | the reference sheet |
| `Assistant/` | [assistant](ipad/assistant.md) | the assistant, its field and dictation |
| `Account/` | [account](ipad/account.md) | sign-in, environments, online copies, Settings' account and profile, About |

Which folder may use which (blueprint 5.2): `Platform` uses nothing above it; a feature uses `Platform` and, where the
blueprint's table says so, reads Selection; only `Workspace` knows several features. The `dependencies` check enforces
it (`IPAD_FOLDER_USES` in `tools/quality/dependencies.mjs`, `governance/quality/README.md`). The edges the app had when
the check came are `ipad-folder` entries of `tools/quality/baseline.json`, one per file and type named, which the
folders' maps do not repeat: `grep '"ipad-folder","file":"src/ipad/App/MotiffLab/<Folder>/' tools/quality/baseline.json`.

## The UI walk

- `tests/ipad/MotiffLabScreens` (the `Screens` scheme): `ScreensUITests` runs the journeys, each naming the UX baseline
  ids it protects; `Walk.swift` drives the app and reads the probe (the bar's mode, «Вид» and Sources through their
  menus since v1.11: `chooseMode`, `openView`, `openSources`, by the ids `ml-bar-mode`, `ml-bar-view` and the rows'
  `ml-mode-<mode>`, `ml-instrument-<choice>`, the Settings sheet's `ml-settings-<section>` and `ml-settings-pane`;
  `pressRow` for a popover's row; `said(_:)` for words inside a longer label, as a text with links); the journeys are in `ScoreJourneys.swift`,
  `SwitchJourneys.swift`, `PictureJourneys.swift` (1.7–1.10's places, for the pictures only), `MapJourneys.swift`
  (v1.19: the map's harmony scheme, its «Сыграть раздел» by `ml-scheme-play`) and `FirstRunJourneys.swift`
  (v1.12: the first-launch page and the first hints, for the pictures; every other launch reads the hints as gone,
  `-motiff.firstHints.done`, and `Start.hints` launches with them); `ScreensPdf.swift` and
  `ScreensRecording.swift` write the PDF and the WAV it opens. The probe: `ScreensProbe.line()`
  (`Platform/ScreensHook.swift`, Debug only, under `-ml-screens`); `ScreensHook.project(for:recording:)` makes the file
  given into a piece with notes and its PDF (`-ml-screens-both`) or a recording's piece (`-ml-screens-recording`).
- `PolkaGalleryUITests.swift` pictures the kit «Полка»'s gallery (`-ml-polka-gallery`), `PolkaPieceUITests.swift` the
  piece screen of «Полка» (`-ml-polka`, `-ml-polka-panel`) in both orientations, its shelf, «Скорость», «Ещё» and
  sight-reading, dark when the pictures are asked for ([polka-piece](ipad/polka-piece.md)),
  `PolkaLibraryUITests.swift` its library (`-ml-polka`) in both orientations and themes ([polka-library](ipad/polka-library.md)).
- The speed tests ([`../performance-baseline.md`](../performance-baseline.md)), only with `SPEED_TEST`: `Speed.swift`
  the harness, no screen in it; `SpeedUITests.swift` and `SpeedJourneys.swift` 1.19's thin journeys.

## Rules not to break

- The score's screen never resizes for the keyboard: a chat keeps itself clear of it (`AskFlow`, `KeyboardRoom`); the
  bottom shelf rises only above a hidden keyboard's bar (`KeyboardLift(barOnly:)`). The tap that hides the keyboard never acts on
  the music (`TypingShield`); no field takes the focus by itself. Dictation never leaves the device.
- Nothing in `src/ipad/App` changes analysis or variation data; drafts come from music-core and only the player accepts them.
- Every interface string in English and Russian; colours, sizes and timings are tokens.
