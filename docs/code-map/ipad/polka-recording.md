# Code map: iPad `Workspace/PolkaRecording/` (the recording's screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaRecording`. Version 2.0, stage 2 (brief 4.13.10; canvas B-145, B-118, B-10):
the screen of a piece that is only its recording, for picking music up by ear. Built of the kit
([polka-kit](polka-kit.md)) on the piece screen's one frame ([polka-piece](polka-piece.md), `PolkaPieceFrame`) and the
recording's player ([playback](playback.md), `RecordingPlayer`). This part opens the recording and plays it with a
looped segment; saved segments, marks, the panel «Звук записи», zoom, the exact edges, the pencil, «Получить ноты из
записи», the materials and «К нотам» are later parts.

## Files

- The way in: the library opens a piece whose `OpenPiece.recording` is set on this screen
  ([polka-library](polka-library.md), `PolkaLibraryRoot.opens`, `mayOpen`), and its «Библиотека» comes back.
- `PolkaRecordingSession.swift`: the open recording. It owns the `RecordingPlayer`, the sound's state (`Sound`:
  `loading`, `ready`, `missing` when no copy of the sound is on this iPad, `failed` with the player's reason), the
  wave (`RecordingWave.read` at `RecordingWave.fine`, side by side with the player's `load`), the notice over the
  shelf, and `moves`, which counts every change of the player's and every touch, so that what shows the sound's place
  is drawn anew while the sound stands. The musician's actions: `play` (marks `play.sound`; a press the audio cannot
  take is told), `place(at:)` and `step(later:)` (a touch of the wave and VoiceOver's step), `toggleRepeat`,
  `stepTempo`, `markEdge` («Отсюда» or «Досюда», whichever the shelf shows, dropped when it follows another at once),
  `clearSegment`. The words: `placeWords` (the place block's two lines and what VoiceOver hears), `hint` (the line
  under the wave), `soundWaits` (why what needs the sound cannot act), both from `Sound.words` (each trouble with the sound in its own
  words: a file not read is not the iPad's audio that did not start), `listenTitle` (Play's name, which the texts
  send the musician to). `heard(at:)` asks the player where the sound is
  once a frame for all the rows; `publishChange(forVoiceOver:)` draws the screen anew for the wave's look at the playing sound
  while VoiceOver runs, so the place a row says is true.
- `PolkaRecordingScreen.swift`: `PolkaRecordingScreen` (the frame with the header, the wave and the shelf; no strip
  and no panel yet; the session's notice over the foot of the wave, where the notes' stands: `PolkaPieceOverFoot`) and `PolkaRecordingHeader` (the top bar: «Библиотека», «Запись», the title, the recording's
  length, «Ещё» with «Сведения о пьесе»).
- `PolkaRecordingWaveView.swift`: `PolkaRecordingWaveView` (the rows in one scroll, the line under them, the row the
  playing sound enters brought into view), `PolkaRecordingRow` (a row: the bars, the segment, the sound's line and its
  time, the time written under it; one VoiceOver element), `PolkaRecordingBars` and `PolkaRecordingBarsShape` (a row's
  bars; equal bars are not made again), `PolkaRecordingStripes` (the hatching of a segment with no end yet),
  `PolkaRecordingFollowing` (what follows the sound: a `TimelineView` that runs only while the sound plays).
- `PolkaRecordingShelf.swift`: the shelf of B-145: the place block in its three states, Play, «Повтор», the one button
  «Отсюда» or «Досюда», the speed, in the kit's `PolkaShelfRows` as the notes' shelf; two rows in portrait.
- Outside the folder, because they hold numbers of time and the folder holds none but 0, 1 and 2:
  `Workspace/RecordingWaveRows.swift` (the rows' arithmetic: seconds a row, a moment's row and place, a touch's
  moment, a segment's part of a row, the bars of the last row, the time labels), `Workspace/RecordingMarkPresses.swift`
  (which press of «Отсюда» or «Досюда» counts), `Workspace/RecordingSeed.swift` (Debug: the walk's recording).
- The accessibility ids the walk finds: `ml-wave`, `ml-recording-hint`, `ml-shelf`; the probe line names the screen
  `recording` with ` at= length= sel= loop= playing= tempo= wave=` (`ScreensProbe.recording`, set by the session).
- The words: `polkaRecording.*` in `Workspace/Words/Workspace.{en,ru}.json`.

## The contract others may rely on

- One owner of each state: the position, the segment, «Повтор», the speed and why the sound stopped are the
  player's; the views read them as they are drawn and observe the session alone, which republishes the player's
  changes as `moves`. A later part adds its shelf items to `PolkaRecordingShelf`, its top bar controls to
  `PolkaRecordingHeader`, its panel and strip through the frame's slots, and its marks over a row in
  `PolkaRecordingRow`, without a second copy of the segment or the position.
- The wave is not made again as the sound moves: a row's bars are `Equatable` views compared by the wave's levels (the
  same array), and only `PolkaRecordingFollowing`'s content is drawn each frame, while the sound plays.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder), a measure only the canvas
  gives is in `tools/polka/kit-measures.json` (`wave-*`).
- Nothing is saved from this screen yet.

## The state it owns

The session: the sound's state, the wave, the notice, `moves`, the last press of «Отсюда» or «Досюда». The header:
whether «Ещё» is open (`PolkaMoreButton`). Everything of the sound is `RecordingPlayer`'s, the speed its
`TempoSetting`'s.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet. Walk: `tests/ipad/MotiffLabScreens/PolkaRecordingUITests.swift` (landscape and
portrait; the dark theme with the pictures). Speed: `SpeedUITests.testRecordingOpen`, `testRecordingPlay`,
`testRecordingTap`. Tests: `MotiffLabTests/RecordingWaveRowsTests.swift`, `PolkaRecordingSessionTests.swift`,
`RecordingPlayerTests.swift` (why the sound stopped). Edge cases: `docs/ui-edge-cases.md`, `E-recscreen-*`.
