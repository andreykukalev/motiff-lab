# Code map: iPad `Workspace/PolkaRecording/` (the recording's screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaRecording`. Version 2.0, stage 2 (brief 4.13.10, 4.13.11, 4.16; canvas B-145,
B-146, B-147, B-118, B-10): the screen of a recording, for picking music up by ear: of a piece that is only its
recording, and of a recording of a piece with notes, opened from the top bar's pair or its list of sources
([polka-piece](polka-piece.md), `PolkaPieceMaterials`). Built of the kit ([polka-kit](polka-kit.md)) on the piece
screen's one frame (`PolkaPieceFrame`, [polka-shared](polka-shared.md)) and the recording's player ([playback](playback.md), `RecordingPlayer`). It
opens the recording, plays it with a looped segment, draws the wave close with the exact edges, and keeps the
recording's sound («Звук записи») and its saved segments and marks («Отрезки записи», «Метка», B-148) through the
facade; the pencil and «Распознать» of a recording are later parts.

## Files

- The way in: the library opens a piece whose `OpenPiece.recording` is set on this screen
  ([polka-library](polka-library.md), `PolkaLibraryRoot.opens`, `mayOpen`), and its «Библиотека» comes back.
- `PolkaRecordingSession.swift`: the open recording (`init(piece:original:)`: the piece's own recording, or the one
  of `sources.layers` named). It owns the `RecordingPlayer`, the `RecordingWorkKeeper` (`settings`), how close the
  wave is drawn (`zoom`: nil is the whole recording in rows), the sound's state (`Sound`:
  `loading`, `ready`, `missing` when no copy of the sound is on this iPad, `failed` with the player's reason), the
  wave (`RecordingWave.read` at `RecordingWave.fine`, side by side with the player's `load`), the notice over the
  shelf, and `moves`, which counts every change of the player's and every touch, so that what shows the sound's place
  is drawn anew while the sound stands. The musician's actions: `play` (marks `play.sound`; a press the audio cannot
  take is told), `place(at:)` and `step(later:)` (a touch of the wave and VoiceOver's step of a tenth of a second),
  `scrub(to:jump:)` (the cursor dragged, the playback model's drag of the black playhead), `toggleRepeat`,
  `markEdge(_:)` («Отсюда» or «Досюда», each its own button at any moment, dropped
  when it follows its own last at once), `edgeHint(_:at:)` (the canvas line each says for VoiceOver), `grown(at:)`
  (the segment growing behind the cursor while its end is open), `clearSegment`; the exact edges: `nudge(_:later:)` and `canNudge` (the cards' «Чуть
  раньше» and «Чуть позже», the player's 100 ms), `moveEdge(_:to:)` (a handle dragged, to the tenth of a second),
  `wholeSegment` (the one rule «the segment has both ends»); the zoom: `zoomCloser` (from the whole recording with a
  whole segment the segment fills three quarters of the row, else a step), `zoomFarther`, `showWhole`, `pinch` and
  `endPinch`, `drag(from:by:)` (the close row moved along the recording), `soundInView` and `followSound` («Вернуться
  к игре»), each zoom step marked `zoom` (`PolkaSpeed`); `announceZoom` tells VoiceOver how much is on the screen, and
  the wave's views call it after a button or a pinch (no zoom change posts by itself). The session reads the kept sound as it appears, waits for the
  piece's changes to be in its file as it goes and when the app is no longer the active one (`disappeared`, `leftActive`), and has where the
  musician stopped on this iPad kept (`left`: `Workspace/RecordingLeftPlace.swift`, `RecordingLeftPlace`, the one reader and writer of
  `ViewStates.recordingPlace` there: as the sound stops, soon after the cursor was put elsewhere, now and then while it sounds, E-save-7), sought to,
  paused, as the sound opens (`open`, E-recscreen-33). The words: `placeWords` (the place block's two lines and what VoiceOver hears: a segment's length over its ends, R-01, one whose end is open as far as it has grown behind the cursor, R-06, the block following the sound then), `span(from:to:)` and `length(from:to:)` (the one way a segment's ends and length are written, to the tenth of a second, E-recsaved-16),
  `zoomWords` (how much of the recording a row shows), `hint` (the line
  under the wave), `soundWaits` (why what needs the sound cannot act), both from `Sound.words` (each trouble with the sound in its own
  words: a file not read is not the iPad's audio that did not start), `listenTitle` (Play's name, which the texts
  send the musician to). `heard(at:)` asks the player where the sound is
  once a frame for all the rows; `publishChange(forVoiceOver:)` draws the screen anew for the wave's look at the playing sound
  while VoiceOver runs, so the place a row says is true.
- `PolkaRecordingSaved.swift`: the session's part for the saved segments and marks: `entries` and `current` (read
  from the keeper), `keepsNothing` and `cannotSave` (why nothing can be kept), `open(_:)` (a touch of an entry: a
  segment is the loop, «Повтор» on, and plays, marked `play.sound`; a mark moves the sound), `askToSave`, `name` and
  `keep(_:as:)` (`Naming`: a stretch being saved or an entry named), `addMark` and `mark(at:)`, `remove`, `drop` and
  `restore` (the notice's «Вернуть» through the session's `bringBack`), `offer` («Назвать закладку» of the
  bookmark's notice; a mark is a «Закладка» in every word, its saved fields keep their names), the shelf's arrows
  (`savedSegments`, `nextSegment` and `previousSegment`, which open the neighbouring saved segment by the pure
  `neighbour(of:cursor:starts:after:)` or say there is none), and an entry's words (`title`, `time`, `called`, `described`, `touchWords`).
- `PolkaRecordingTouch.swift` (Andrei 18.12): the session's part for a finger on the wave, by what it took
  (`Workspace/RecordingWaveTouch`): `taken(at:in:of:)`, `handles(in:of:)`, `beginDraw`, `draw(to:moved:)`,
  `endDraw(cancelled:)` (`Drawing`): a new segment drawn past a finger's slip of 24 pt (the stylus's 10) by the player's `draw`, across rows; the cursor
  scrubbed (the model's `.grab`, drag, `.release`); an edge moved by the finger's way while the player's `audition`
  plays its second round; a playing sound waits and goes on at release; `replaced`, the segment before, dashed.
- `PolkaRecordingTouches.swift`: `PolkaRecordingTouches`, the one gesture of the rows and the close row
  (`Platform/DragAlong`) in their space, the rows' bars read by `PolkaRecordingBarsKey`; `PolkaRecordingRowReach`, which tells them and takes the cursor's knob over them; and `PolkaRecordingLoupe`
  (the 360×160 loupe of a dragged edge, with its time in tenths, over the finger or under it at the top).
- `PolkaRecordingSegmentsPanel.swift`: «Отрезки записи» (B-148): `PolkaRecordingSegmentsPanel` (the list in the
  recording's order, «Сохранённых отрезков нет» as `PolkaMissingLine` and the read-only line), `PolkaRecordingEntryRow` (a row and its button with «Назвать» or
  «Переименовать» and «Удалить», VoiceOver's actions too), `PolkaRecordingSegmentsPanelHost` (the panel's host with
  the counts, what a touch of a row does as that row's footnote in an (i), and the footer «Сохранить выделенное как отрезок» with, over it, what the segment lacks, `PolkaSegmentLacks.swift`:
  «Отрезок не задан», «Конец не задан», the shelf's «Повтор» and `cannotSave` read the same), `PolkaRecordingNaming` (the name's dialog over the
  screen, the shared `PolkaNameDialog`).
- `PolkaRecordingFlags.swift`: `PolkaRecordingFlags`, the flags of the entries over a row of the wave, each a button
  that opens its entry, laid out by `PolkaRecordingFlagLanes` (names that would meet in lanes, the lowest over the
  cursor's knob, `lanes(of:gap:)`), and `PolkaRecordingFlagLines`, their lines down the row's bars.
- `PolkaRecordingScreen.swift`: `PolkaRecordingScreen` (the frame with the header, the wave, the shelf and one of «Отрезки
  записи» and «Звук записи» as its panel (`Panel`), the name's dialog over it, the strip; the session's notice over the foot of the wave, not over the line under it) and
  `PolkaRecordingHeader` (the top bar: «Библиотека», «Запись», the title, the source picker of a piece with notes, which leads to them, «Ещё» with «Сведения о пьесе»; the recording's length
  is the strip's to say).
- `PolkaRecordingStrip.swift`: `PolkaRecordingStrip`, the whole recording in `PolkaStrip.swift`, thin or open, by the rule of
  `PolkaStripOpening.swift` (`PolkaStripModel`, its owner; tests `PolkaStripOpeningTests`), until the piece's map takes its place in build 1.34 (kit «у записи та же тонкая линия волны с отрезком латунью», R-01): the wave as a
  thin line of bars (`PolkaRecordingStripBars`, `Equatable`, `Look.strip`), the segment as an `edge` line, the stretch
  on the screen (`PolkaRecordingSession.stretchInView`, from the rows the wave's view reports, `sawRows`, or the zoom)
  and the cursor; open, taller, with the segment's name and ends and the cursor's moment of the length; a touch of the
  open track brings that moment into view (`show(moment:)`, `wanted`) and moves neither the cursor nor the segment.
- `PolkaRecordingWaveView.swift`: `PolkaRecordingWaveView` (the zoom line; the whole recording as rows in one scroll,
  or the close row, the room around it taking the drag as a layer behind it, never as its container's content
  shape, which would be the row's frame for VoiceOver; the line under them; the row the playing sound enters brought into view while the musician has
  not scrolled away from it, else «Вернуться к игре»; a pinch), `PolkaRecordingRow` (a row in either look, `Look`:
  the bars, the segment as a place (fill, brackets, ring handles), the red cursor with its knob, the time written
  under it; one VoiceOver element, adjustable by a tenth of a second), `PolkaRecordingBars` and `PolkaRecordingBarsShape`
  (a row's bars, each as high as `RecordingWave.height(of:)` gives, the levels in decibels from −60 dBFS,
  E-recscreen-28; equal bars are not made again), `PolkaRecordingFollowing` (what follows the sound: a `TimelineView`
  that runs only while the sound plays; the open segment growing behind the cursor and the cursor). The rows' ring
  handles are adjustable edges for VoiceOver; a drag is taken by `PolkaRecordingTouches`.
- `PolkaRecordingClose.swift`: what B-146 adds to the wave: `PolkaRecordingZoomLine` (how much a row shows, «Показать
  больше записи», «Растянуть запись», «Вся запись»), `PolkaRecordingEdges` (the cards «Начало» and «Конец» with the
  edge's time, «Чуть раньше» and «Чуть позже», which repeat while held; each time adjustable for VoiceOver),
  `PolkaRecordingWave` (the wave's measures).
- `PolkaEdgeKnob.swift`: `PolkaEdgeKnob`, the ring handle at the foot of an edge (`PolkaWaveRing`) and its drag, of a
  video's sound's stretch ([polka-intake](polka-intake.md)); the recording's rings are taken by the wave's one gesture.
- `PolkaWaveMarks.swift`: what a row of a wave draws about its bars, the recording's (`PolkaRecordingRow`) and a
  video's sound's alike (one look, E-video-9): `PolkaWavePlace`, `PolkaWaveBrackets`, `PolkaWaveRing` (the segment or
  the stretch as a place in the notes; dashed while replaced), `PolkaWaveCursor` (the red cursor with its knob, its
  time while dragged), `PolkaWaveEdge` (an edge's line, in the loupe), `PolkaWaveLabels` (the times under a row by
  `RecordingWaveRows.labels`, those a ring or a bracket would cover left out by `RecordingWaveRows.clear`, and
  `time`/`exact`, the one way a wave writes a moment).
- `PolkaRecordingSoundPanel.swift`: «Звук записи» (B-147, brief 4.13.11): `PolkaRecordingSoundPanel` (the pause
  between laps, the pitch in semitones and cents with «Сбросить», each heading's footnote in an (i); a piece opened to
  read says that nothing is kept) and `PolkaRecordingSoundPanelHost` (the shared `PolkaPiecePanelHost` with the row of
  the segment and the footer «Вернуть как в записи»). Every limit and choice is from music-core's answer.
- `PolkaRecordingShelf.swift`: the light shelf (kit «Полка „Место в центре“», R-01), the notes' own components in the same
  order: the sound, «Повтор», then the icon buttons «Отсюда» and «Досюда» where the notes have the hands (18.12 and 22.12;
  no pointer hint, their words VoiceOver's; «Досюда» lit while the end is open); in the middle the segment
  (`PolkaPlaceBlock`, one width in all its states, E-recscreen-31, no flag and no «^») between the arrows to the saved segments, with no numbers; the
  speed (`PolkaSpeedControl`, through the keeper), the metronome's and the way back's places empty; at the side the bookmark, then the
  icons «Отрезки» and «Звук записи» (each opens and closes its panel).
- Outside the folder, because they hold numbers of time and the folder holds none but 0, 1 and 2:
  `Workspace/RecordingWaveRows.swift` (the rows' arithmetic: seconds a row, a moment's row and place, a touch's
  moment, a segment's part of a row and its `edges` in it, the bars of the last row, the time labels by the scale; one row of any stretch
  for the close view; `follows`, whether the rows still follow the playing sound), `Workspace/RecordingWaveZoom.swift` (`RecordingWaveZoom`: points a second and the moment in
  the middle; its `Scales` (the whole recording's and the closest, a bar for a fine level), closer, farther, a pinch,
  the row dragged, the row following the sound, and `follows`: a look for the playing sound leaves the row under the
  finger alone; `RecordingSegment.tenth(of:)`), `Workspace/RecordingSoundChoices.swift`
  (what the panel and the shelf's speed take of music-core's limits: the pauses, the ranges; `RecordingSoundChange`; the
  signed number of the pitch), `Workspace/RecordingWorkKeeper.swift` (`RecordingWorkKeeper`: the recording's segments, marks
  and sound as music-core keeps them, the one reader and writer of its answer `work`: `recordingWork` read, `setRecordingSound` and `resetRecordingSound`, and `add`, `rename`, `remove`, `restore` of a segment or mark (answered once in the piece's file, refused for a piece opened to read), asked one after
  another, each change given to the player at once and the answer's values after the last call only; the piece's file is written after each change by
  `PieceFileKeeper`, [platform](platform.md), and `save` waits for that), `Workspace/RecordingEntries.swift` (the rules of the kept entries over `RecordingWorkAnswer`: which saved segment is the one in the loop, the entry a call made, a stretch held to the length music-core knows, the counts), `Workspace/RecordingMarkPresses.swift` (which press of «Отсюда»,
  «Досюда» or «Метка» counts), `Workspace/RecordingWaveTouch.swift` (what a finger on the wave takes: a handle, the
  cursor, a new segment past a slip; handles spread on a short segment; the row of a place),
  `Platform/DragAlong.swift` (the one gesture «the first movement decides»), `Playback/RecordingScrub.swift` (what a
  gesture sounds, [playback](playback.md)), `Workspace/RecordingSeed.swift` (Debug: the walk's recordings, `-ml-screens-recording` a piece
  that is only a recording, `-ml-screens-materials` the example's notes with a recording, added with the fields
  Sources adds one with, `OriginalSounds.Picked.addition`; `-ml-screens-incoming` a file that comes from another app,
  [polka-intake](polka-intake.md)).
- A recording whose sound is not on this iPad (`Sound.missing`) offers «Добавить файл записи» under its words
  (`PolkaRecordingMissingSound.swift`, with `PolkaRecordingSession.restoreSound(from:)`): the file becomes this
  recording's sound (`RecordingIntake.restore`; a file refused is told by `PolkaSoundRefusal.notice`, short with the rest in its (i)) and `open()` runs
  again (the part of `appeared` that opens the sound and reads the wave); no second piece.
- The accessibility ids the walk finds: `ml-wave`, `ml-recording-hint`, `ml-shelf`, `ml-recording-zoom`,
  `ml-recording-edge-start`, `ml-recording-edge-end`, `ml-recording-back-to-play`, `ml-recording-sound`, `ml-panel`,
  `ml-sound-read-only`, `ml-sound-as-recorded`, `ml-recording-segments`, `ml-recording-mark`, `ml-segments-save`,
  `ml-segments-row`, `ml-segments-empty`, `ml-segments-read-only`, `ml-recording-flag`; the probe line names the screen `recording` with
  ` at= length= sel= loop= playing= tempo= wave= zoom= pause= pitch= kept=` (`ScreensProbe.recording`, set by the session;
  `zoom` is the milliseconds a row shows, 0 for the whole recording; `kept` the saved segments and the marks, counted).
- The words: `polkaRecording.*` in `Workspace/Words/Workspace.{en,ru}.json`.

## The contract others may rely on

- One owner of each state: the position, the segment, «Повтор», the speed, the pitch, the pause between laps and why
  the sound stopped are the player's (what sounds); what is kept of them is music-core's, read and written only by
  `RecordingWorkKeeper`; how close the wave is drawn is the session's `zoom`. The views read them as they are drawn
  and observe the session alone, which republishes the player's and the keeper's changes. A later part adds its shelf items to `PolkaRecordingShelf`, its top bar controls to
  `PolkaRecordingHeader`, its panel and strip through the frame's slots, and its marks over a row in
  `PolkaRecordingRow`, without a second copy of the segment or the position.
- The wave is not made again as the sound moves: a row's bars are `Equatable` views compared by the wave's levels (the
  same array), and only `PolkaRecordingFollowing`'s content is drawn each frame, while the sound plays.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder), a measure only the canvas
  gives is in `tools/polka/kit-measures.json` (`wave-*`).
- A limit of the sound is never written in Swift: the panel's ranges, presets and pauses come from
  `RecordingWorkAnswer.Limits`, a change is sent as the value the player took, and a change music-core refuses is
  read back.
- Saved from this screen: the recording's sound (speed, pause, pitch) and its saved segments and marks, in the
  piece's file, never for a piece opened to read. The segment in the loop is kept only when the musician saves it;
  the list and its order are music-core's, and the screen keeps no copy of it.

## The state it owns

The session: the sound's state, the wave, the notice, `moves`, the last press of «Отсюда» or «Досюда» and of «Метка», `zoom`, whether the strip is open (`strip`, `PolkaStripModel`), the rows in view (`rowsInView`) and the moment the strip asked to see (`wanted`), the
row's width last drawn, the name asked for (`naming`), what a finger on the wave does (`drawing`) and what the notice shown
can bring back or name (`taken`, `removed`, `offered`); the place the musician stopped at, the only writer of
`motiff.recording.place.<project>.<original>` (the library's card reads it). The keeper: music-core's last answer (`work`) and whether a change waits to be saved. The
screen: which panel is open. The wave's view: which rows are in view and whether it
follows the sound. The header: whether «Ещё» is open (`PolkaMoreButton`). Everything that sounds is
`RecordingPlayer`'s, the speed its `TempoSetting`'s.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet. Walk: `tests/ipad/MotiffLabScreens/PolkaRecordingUITests.swift` (landscape and
portrait; the dark theme with the pictures; the journeys `exact`, `sound` and the notes with a recording) and
`PolkaRecordingSegmentsUITests.swift` (the drawn segment, a mark, a segment saved, touched, renamed, removed and
brought back, the flag, the piece opened again; landscape and portrait). Speed:
`SpeedUITests.testRecordingOpen`, `testRecordingPlay`, `testRecordingTap`, `testRecordingSoundPanel`, `testRecordingSegmentsPanel`, `testRecordingSegmentPlay`,
`testRecordingZoom`, `testNotesToRecording`, `testRecordingToNotes`. Tests: `MotiffLabTests/RecordingWaveRowsTests.swift`,
`RecordingWaveZoomTests.swift` (the zoom's rules and the panel's choices), `PolkaRecordingSessionTests.swift`, `PolkaRecordingSavedTests.swift`, `PolkaRecordingTouchTests.swift` (the gesture's rules, the drawing, the cursor and the edges dragged), `RecordingEntriesTests.swift` (both on `RecordingSessionTestCase.swift`),
`PolkaPieceMaterialsTests.swift`, `RecordingPlayerTests.swift` (why the sound stopped). Edge cases: `docs/ui-edge-cases.md`, `E-recscreen-*`, `E-recsaved-*`, `E-reccursor-*`.
