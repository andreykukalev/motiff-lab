# Code map: iPad `Workspace/PolkaRecording/` (the recording's screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaRecording`: the screen of a recording, for picking music up by ear (kit rules, «Запись: подбор на
слух»; canvas ZV-01, ZV-04, ZV-05, ZV-16, ZV-17, ZV-24, ZV-29, ZV-30, ZV-31, ZV-40, B-148; brief 4.13.10): of a piece that is only its recording, and of a recording of
a piece with notes ([polka-piece](polka-piece.md), `PolkaPieceMaterials`). On the piece screen's one frame (`PolkaPieceFrame`,
[polka-shared](polka-shared.md)) and the recording's player ([playback](playback.md), `RecordingPlayer`).

## Files

- The way in: the library opens a piece whose `OpenPiece.recording` is set on this screen
  ([polka-library](polka-library.md), `PolkaLibraryScreen.mayOpen`), and its «Библиотека» comes back.
- `PolkaRecordingSession.swift`: the open recording (`init(piece:original:)`). It owns the `RecordingPlayer`, the `RecordingWorkKeeper`
  (`settings`), the wave's `sheet`, the sound's state (`Sound`), the levels (`wave`), the notice, and `moves`, which counts every change of the
  player's and every touch. The musician's actions: `play` (`press`, the same with the wave left as it stands), `place(at:)`, `step(later:)`, `scrub(to:jump:)`, `toggleRepeat`, `markEdge(_:)`
  (an edge at the cursor), `nudge(_:later:)`, `moveEdge(_:to:)`, `clearSegment`, `scale(closer:)`; `grown(at:)`, a segment whose end is open;
  `wholeSegment`, the one rule «the segment has both ends». The words: `placeWords`, `span(from:to:)` and `length(from:to:)` (the one way a
  segment is written, E-recsaved-16), `hint` (only what stands in the way of the sound), `soundWaits`, `listenTitle`. `heard(at:)` asks the
  player once a frame for all; `publishChange(forVoiceOver:)`. `left` (`RecordingLeftPlace`) keeps where the musician stopped (E-recscreen-33).
- `PolkaRecordingSheet.swift`: `PolkaRecordingSheet`, the one owner of how the wave stands: how close (`closer`), the `layout`
  (`Workspace/RecordingWaveLayout.swift`: seconds a row, what shows at an offset, all the arithmetic), how far scrolled (`scrolling`, a
  `PolkaScrollWatch` that `stays`) and whether it `follows` the sound. `shown` in ms; `show(_:)`, `follow(_:)`, `goes(with:)`, `lead(to:)` (the
  map), `turn(later:)`, `pinch(by:about:)`, `scale(closer:)`. Nothing here moves the cursor, the segment or the sound.
- `PolkaRecordingSaved.swift`: the saved segments and marks: `entries`, `current`, `savedSegments`, `open(_:)`, `toggleSaved` (the bar's flag),
  `askToSave`, `name`, `keep(_:as:)` (`Naming`), `remove`, `drop`, `restore`, the arrows (`nextSegment`, `previousSegment`, the pure
  `neighbour(of:cursor:starts:after:)`), why nothing can be kept (`keepsNothing`, `cannotSave`) and an entry's words.
- `PolkaRecordingTouch.swift` (Andrei 18.12): the session's part for a finger on the wave, by what it took
  (`Workspace/RecordingWaveTouch`): `taken(at:in:of:)`, `handles(in:of:)`, `beginDraw`, `draw(to:moved:)`,
  `endDraw(cancelled:)` (`Drawing`): a new segment drawn past a finger's slip of 24 pt (the stylus's 10) by the player's `draw`, across rows; the cursor
  scrubbed (the model's `.grab`, drag, `.release`); an edge moved by the finger's way while the player's `audition`
  plays its second round; a playing sound waits and goes on at release; `replaced`, the segment before, dashed.
- `PolkaRecordingTouches.swift`: `PolkaRecordingTouches`, the one gesture of the rows
  (`Platform/DragAlong`) in their space, the rows' bars read by `PolkaRecordingBarsKey`; `PolkaRecordingRowReach`, which tells them and takes the cursor's knob over them; and `PolkaRecordingLoupe`
  (the 360×160 loupe of a dragged edge, with its time in tenths, over the finger or under it at the top).
- `PolkaRecordingSegmentsPanel.swift`: «Отрезки записи» (B-148): `PolkaRecordingSegmentsPanel` (the list in the
  recording's order, «Сохранённых отрезков нет» as `PolkaMissingLine` and the read-only line), `PolkaRecordingEntryRow` (a row and its button with «Назвать» or
  «Переименовать» and «Удалить», VoiceOver's actions too), `PolkaRecordingSegmentsPanelHost` (the panel's host with
  the counts, what a touch of a row does as that row's footnote in an (i), and the footer «Сохранить выделенное как отрезок» with, over it, what the segment lacks, `PolkaSegmentLacks.swift`:
  «Отрезок не задан», «Конец не задан», the shelf's «Повтор» and `cannotSave` read the same), `PolkaRecordingNaming` (the name's dialog over the
  screen, the shared `PolkaNameDialog`).
- `PolkaRecordingFlags.swift`: the entries' names over a row, on one line (`places(_:width:)`, E-recsaved-13), each a button that opens its
  entry, and `PolkaRecordingFlagLines` down the bars.
- `PolkaRecordingScreen.swift`: `PolkaRecordingScreen` (header, wave, map, bar and one `Panel` of three), `PolkaRecordingTells` on the map's line,
  `PolkaRecordingHeader` («2:54 · Бетховен» under the title, `line(length:composer:)`; «Закладки» opens the segments).
- `PolkaRecordingMore.swift`: «•••» (ZV-31): «Закладки» where the bar has no room, «Звук записи», «Подсказки», «Материалы пьесы» with several sources (the list in
  place of the rows), details; lit while the pitch or the bass is not the recording's own or a hint is open.
- `PolkaRecordingMap.swift`: the whole recording on the shared `PolkaMap`, in ms: its wave and segment (`PolkaRecordingMapPicture`), the saved segments
  as `PolkaMapPicture` sections (`over`), led to `sheet.lead(to:)`.
- `PolkaRecordingWaveView.swift`: the rows in one scroll with the strip at the right, the pinch, the line under them;
  `PolkaRecordingFollowing`, what follows the sound: a `TimelineView` that runs only while it plays.
- `PolkaRecordingRow.swift`: `PolkaRecordingRow` (`Look`: how tall and how wide apart the bars): bars (the segment's `ink`, the rest
  `control-border`), the segment as a place, the cursor, the times, the handles; one VoiceOver element with the segment's edges and the scale as
  actions. `PolkaRecordingBars`, `PolkaRecordingBarsShape` (heights by `RecordingWave.height(of:)`, E-recscreen-28; equal bars are not made again).
- `PolkaEdgeKnob.swift`: `PolkaEdgeKnob`, the ring handle at the foot of an edge (`PolkaWaveRing`) and its drag, of a
  video's sound's stretch ([polka-intake](polka-intake.md)); the recording's rings are taken by the wave's one gesture.
- `PolkaWaveMarks.swift`: what a row of a wave draws about its bars, the recording's (`PolkaRecordingRow`) and a
  video's sound's alike (one look, E-video-9): `PolkaWavePlace`, `PolkaWaveBrackets`, `PolkaWaveRing` (the segment or
  the stretch as a place in the notes; dashed while replaced), `PolkaWaveCursor` (the red cursor with its knob, its
  dot under the bars, its time while dragged), `PolkaWaveEdge` (an edge's line, in the loupe), `PolkaWaveLabels` (the times under a row by
  `RecordingWaveRows.labels`, those a ring or a bracket would cover left out by `RecordingWaveRows.clear`, and
  `time`/`exact`, the one way a wave writes a moment).
- `PolkaRecordingSoundPanel.swift`: «Звук записи» (ZV-17, brief 4.13.12): how far the recording lies from the piano with «Подстроить»
  (`PolkaRecordingTuning`: measured once the panel is open, `off(_:moved:)` says when it is told), «Бас на октаву выше», the pitch in semitones and
  cents (a double touch of the number, or VoiceOver's action, is the recording's own); its limits are music-core's answer. `PolkaRecordingSoundPanelHost`.
- `PolkaRecordingBalance.swift`: «EQ» in the bar (`PolkaRecordingEqualiser`) and its popover's slider from «Бас» to «Высокие» (ZV-16).
- `PolkaRecordingViews.swift`: «Клавиши» and «Волна» at the bar's end. `PolkaRecordingKeyboard.swift`: the keyboard under the wave (ZV-30):
  `PolkaRecordingKeyboard` with the line that says why no key is lit, `PolkaKeyNames`, `PolkaPiano` (the drawn keys, equal while the same are lit).
- `PolkaRecordingHintsPanel.swift`: «Подсказки» (ZV-18 to ZV-24, brief 4.13.11): the rows, the segment under the title, the footnote that a hint may be
  wrong, `PolkaRecordingHintsFollowing` (tells the model the segment, the pitch and the named places as they change). `PolkaRecordingHintMarks.swift`: what
  the open hint marks: `PolkaPianoSigns` over the keys, `PolkaRecordingOverRow` over a row of the wave (the flags, or the basses' tags, `PolkaRecordingBassTags`).
- `PolkaRecordingShelf.swift`: the bar: Play, «Цикл», the arrows, `PolkaRecordingRegion` (the segment with its flag and cross) in the middle of the screen,
  the speed, «EQ», the views; one row from `PolkaRecordMeasure.wide`, else two. `PolkaRecordingButton.swift`: its button (`lit`, `unavailable`).
- `PolkaSpeedControl.swift`: the bar's speed, «0.7×», and its popover (R-05; ±5 % a step, presets, slider); the speed is the caller's binding, and so is
  whether it is open (E-speed-4).
- Outside the folder, because they hold numbers of time and the folder holds none but 0, 1 and 2:
  `Workspace/RecordingWaveRows.swift` (the rows' arithmetic: a moment's row and place, a touch's moment, a segment's part of a row, the
  labels; one row of any stretch for a video's sound and the loupe), `RecordingWaveLayout.swift` (above), `Workspace/RecordingSoundChoices.swift`
  (what the panel and the shelf's speed take of music-core's limits: the ranges; `RecordingSoundChange`; the
  signed number of the pitch), `Workspace/RecordingWorkKeeper.swift` (`RecordingWorkKeeper`: the recording's segments, marks
  and sound as music-core keeps them, the one reader and writer of its answer `work`: `recordingWork` read, `setRecordingSound`, and `add`, `rename`, `remove`, `restore` of a segment or mark (answered once in the piece's file, refused for a piece opened to read), asked one after
  another, each change given to the player at once and the answer's values after the last call only; the piece's file is written after each change by
  `PieceFileKeeper`, [platform](platform.md), and `save` waits for that), `Workspace/RecordingEntries.swift` (the rules of the kept entries over `RecordingWorkAnswer`: which saved segment is the one in the loop, the entry a call made, a stretch held to the length music-core knows, the counts), `Workspace/RecordingHints.swift` (`RecordingHints`, the one owner of the hints: `look(_:)`, `show`, `toggle`, `choose(home:)`, its answer from `PieceCore.recordingHints`, `marks`), `Workspace/RecordingKeyMarks.swift` (which keys a hint or the sound lights), `Workspace/RecordingSoundingKeys.swift` (which keys sound at a moment, over
  `RecordingNotes`, [import](import.md): `follow`, `sounding(at:)`, `range`, `wait`, `show`, `rest`, `wake`), `Workspace/RecordingPianoRange.swift` (where a key lies
  on a keyboard of any width), `Workspace/RecordingKeptBalance.swift` («EQ» and the bass kept on this iPad, `ViewStates.recordingBalance`), `Workspace/RecordingWaveTouch.swift` (what a finger on the wave takes: a handle, the
  cursor, a new segment past a slip; handles spread on a short segment; the row of a place),
  `Platform/DragAlong.swift` (the one gesture «the first movement decides»), `Playback/RecordingScrub.swift` (what a
  gesture sounds, [playback](playback.md)), `Workspace/RecordingSeed.swift` (Debug: the walk's recordings, `-ml-screens-recording` a piece
  that is only a recording, `-ml-screens-materials` the example's notes with a recording, added with the fields
  Sources adds one with, `OriginalSounds.Picked.addition`; `-ml-screens-incoming` a file that comes from another app,
  [polka-intake](polka-intake.md)).
- A recording whose sound is not on this iPad (`Sound.missing`) offers «Добавить файл записи» under its words
  (`PolkaRecordingMissingSound.swift`, with `PolkaRecordingSession.restoreSound(from:)`): the file becomes this
  recording's sound (`RecordingIntake.restore`; a file refused is told by `PolkaSoundRefusal.notice`, in one line) and `open()` runs
  again (the part of `appeared` that opens the sound and reads the wave); no second piece.
- The accessibility ids: `ml-wave`, `ml-recording-hint`, `ml-map`, `ml-shelf`, `ml-recording-play`, `-loop`, `-speed`, `ml-region`, `ml-region-flag`,
  `ml-region-clear`, `ml-bookmarks`, `ml-recording-sound`, `ml-recording-eq`, `ml-recording-view-keys`, `ml-recording-view-wave`, `ml-recording-keys`, `ml-recording-keys-wait`, `ml-more-materials`, `ml-panel`, `ml-sound-read-only`, `ml-sound-tune`, `ml-segments-save`,
  `ml-segments-row`, `ml-segments-empty`, `ml-segments-unread`, `ml-recording-flag`; the probe names the screen `recording` with ` at= length= sel= loop=
  playing= tempo= wave= row= from= pitch= eq= bass= keys= kept=` (`row` the ms of a row, `from` the first that shows).
- The words: `polkaRecording.*` in `Workspace/Words/Workspace.{en,ru}.json`.

## The contract others may rely on

- One owner of each state: the position, the segment, «Повтор», the speed, what changes the sound (`shaping`) and why
  the sound stopped are the player's (what sounds); what is kept of them is music-core's, read and written only by
  `RecordingWorkKeeper` («EQ» and the bass are this iPad's, `RecordingKeptBalance`); how the wave stands on the screen is `PolkaRecordingSheet`'s. The views read them as they are drawn
  and observe the session alone, which republishes the player's and the keeper's changes. A later part adds its shelf items to `PolkaRecordingShelf`, its top bar controls to
  `PolkaRecordingHeader`, its panel and strip through the frame's slots, and its marks over a row in
  `PolkaRecordingRow`, without a second copy of the segment or the position.
- The wave is not made again as the sound moves: a row's bars are `Equatable` views compared by the wave's levels (the
  same array), and only `PolkaRecordingFollowing`'s content is drawn each frame, while the sound plays.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder), a measure only the canvas
  gives is in `tools/polka/kit-measures.json` (`wave-*`, `record-*`).
- A limit of the sound is never written in Swift: the panel's ranges and the presets come from
  `RecordingWorkAnswer.Limits`, a change is sent as the value the player took, and a change music-core refuses is
  read back.
- Saved from this screen: the recording's sound (speed, pitch) and its saved segments and marks, in the
  piece's file, never for a piece opened to read. The segment in the loop is kept only when the musician saves it;
  the list and its order are music-core's, and the screen keeps no copy of it.

## The state it owns

The session: the sound's state, the wave's levels, the notice, `moves`, the name asked for (`naming`), what a finger on the wave does
(`drawing`), what the notice can bring back (`taken`, `removed`), the place the musician stopped at, the only writer of
`motiff.recording.place.<project>.<original>` (the library's card reads it). The keeper: music-core's last answer (`work`) and whether a change waits to be saved. The
screen: which panel is open. The keyboard (`RecordingSoundingKeys`): whether it shows, its range, the notes at hand. The sheet: the scale, the scrolling, following. The bar: whether the speed's popover is open. Everything that sounds is
`RecordingPlayer`'s, the speed its `TempoSetting`'s.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet. Walk: `tests/ipad/MotiffLabScreens/PolkaRecordingUITests.swift` (landscape and
portrait; the dark theme with the pictures; the journeys `exact`, `sound` and the notes with a recording) and
`PolkaRecordingSegmentsUITests.swift` (the drawn segment, a mark, a segment saved, touched, renamed, removed and
brought back, the flag, the piece opened again; landscape and portrait). Speed:
`SpeedUITests.testRecordingOpen`, `testRecordingPlay`, `testRecordingTap`, `testRecordingSoundPanel`, `testRecordingSegmentsPanel`, `testRecordingSegmentPlay`,
`testRecordingZoom`, `testNotesToRecording`, `testRecordingToNotes`. Tests: `MotiffLabTests/RecordingWaveRowsTests.swift`,
`RecordingWaveLayoutTests.swift`, `PolkaRecordingSheetTests.swift`, `RecordingTimesTests.swift`, `PolkaRecordingSessionTests.swift`, `PolkaRecordingSavedTests.swift`, `PolkaRecordingTouchTests.swift` (the gesture's rules, the drawing, the cursor and the edges dragged), `RecordingSoundingKeysTests.swift`, `RecordingShapingTests.swift`, `RecordingEntriesTests.swift` (both on `RecordingSessionTestCase.swift`),
`PolkaPieceMaterialsTests.swift`, `RecordingPlayerTests.swift` (why the sound stopped). Edge cases: `docs/ui-edge-cases.md`, `E-recscreen-*`, `E-recwave-*`, `E-recsaved-*`, `E-reccursor-*`, `E-recsound-*`, `E-reckeys-*`.
