# Code map: iPad `Workspace/PolkaRecording/` (the recording's screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaRecording`: the screen of a recording, for picking music up by ear (kit rules, «Запись: подбор на
слух»; canvas ZV-01, ZV-04 to ZV-07, ZV-13, ZV-16 to ZV-24, ZV-29 to ZV-34, ZV-37, ZV-40; brief 4.13.10): of a piece that is only its recording, and of a recording of
a piece with notes ([polka-piece](polka-piece.md), `PolkaPieceMaterials`). On the piece screen's one frame (`PolkaPieceFrame`,
[polka-shared](polka-shared.md)) and the recording's player ([playback](playback.md), `RecordingPlayer`).

## Files

- The way in: the library opens a piece whose `OpenPiece.recording` is set on this screen
  ([polka-library](polka-library.md), `PolkaLibraryScreen.mayOpen`), and its «Библиотека» comes back.
- `PolkaRecordingSession.swift`: the open recording (`init(piece:original:)`). It owns the `RecordingPlayer`, the `RecordingWorkKeeper`
  (`settings`), the `bookmarks`, the wave's `sheet`, the sound's state (`Sound`), the levels (`wave`), the notice, and `moves`, which counts every change of the
  player's and every touch. The musician's actions: `play` (`press`, the same with the wave left as it stands), `place(at:)`, `step(later:)`, `touch(at:)` (a touch of the wave; of the sounding segment it calls the signs, `signsCalled`), `scrub(to:jump:)`, `toggleCycle` (kept on this iPad, `ViewStates.recordingCycle`), `turn(later:)` (the pedal), `markEdge(_:)`
  (an edge at the cursor), `clearSegment`, `scale(closer:)`; `grown(at:)`, a segment whose end is open;
  `wholeSegment`, the one rule «the segment has both ends». The words: `placeWords`, `span(from:to:)` and `length(from:to:)` (the one way a
  segment is written, E-recsaved-16), `hint` (only what stands in the way of the sound), `soundWaits`, `listenTitle`. `heard(at:)` asks the
  player once a frame for all; `publishChange(forVoiceOver:)`. `left` (`RecordingLeftPlace`) keeps where the musician stopped (E-recscreen-33).
- `PolkaRecordingSheet.swift`: `PolkaRecordingSheet`, the one owner of how the wave stands: how close (`closer`), the `layout`
  (`Workspace/RecordingWaveLayout.swift`: seconds a row, what shows at an offset, all the arithmetic), how far scrolled (`scrolling`, a
  `PolkaScrollWatch` that `stays`) and whether it `follows` the sound. `shown` in ms; `show(_:)`, `follow(_:)`, `goes(with:)`, `lead(to:)` (the
  map), `turn(later:)`, `pinch(by:about:)`, `scale(closer:)`. Nothing here moves the cursor, the segment or the sound.
- `PolkaRecordingBookmarks.swift`: `PolkaRecordingBookmarks`, what the musician does with the recording's bookmarks (saved segments, marks at a
  point): `entries` in music-core's order, `current`, `choose`, `chooseNeighbour(after:)` and the pure `neighbour(of:cursor:starts:after:)`,
  `toggle` (the flag), `rename` and `name(_:)` (`naming`, the one typed at its place), `leadEdges`, `keepEdges`, `letEdgesGo` (an edge moved
  is the bookmark's), `remove`, `bringBack`, why nothing can be kept (`keepsNothing`, `flagWaits`), numbers and words. It asks its screen
  only through `PolkaRecordingPlacing`, which the session is.
- `PolkaRecordingEdges.swift`: `PolkaRecordingEdges` (`session.edges`), the segment's edges moved: `move(_:to:)` (a finger), `nudge(_:later:)` and
  `lead(_:to:)` (VoiceOver), `moment(of:)`.
- `PolkaRecordingSounds.swift` (#1453): `PolkaRecordingSounds` (`session.sounds`), listening by one sound: `shown` (the sounds that show, by
  `RecordingAttacks` at the sheet's scale), the `wave` with a hump for each, which the rows draw, and the plate: `show`, `close`, `chosen`, `again`,
  `step(later:)`, `take(at:)`, `press`; `snapped(_:)`, an edge at a sound's start. It asks `RecordingNotes` as `.sounds` while the screen is there.
  `PolkaRecordingSoundViews.swift`: the dots, the chosen sound's band and label, the plate «Один звук».
- `PolkaRecordingProbe.swift`: what the UI tests read of the screen.
- `PolkaRecordingTouch.swift` (Andrei 18.12): the session's part for a finger on the wave, by what it took
  (`Workspace/RecordingWaveTouch`): `taken(at:in:of:)`, `handles(in:of:)`, `beginDraw`, `draw(to:moved:)`,
  `endDraw(cancelled:)` (`Drawing`): a new segment drawn past a finger's slip of 24 pt (the stylus's 10) by the player's `draw`, across rows; the cursor
  scrubbed (the model's `.grab`, drag, `.release`); an edge moved by the finger's way while the player's `audition`
  plays its second round; a playing sound waits and goes on at release; `replaced`, the segment before, dashed.
- `PolkaRecordingTouches.swift`: `PolkaRecordingTouches`, the one gesture of the rows
  (`Platform/DragAlong`) in their space, the rows' bars read by `PolkaRecordingBarsKey`; `PolkaRecordingRowReach`, which tells them and takes the cursor's knob over them; and the words
  beside the finger (`fingerWords`: the length of a segment drawn, the time of an edge led).
- `PolkaRecordingBookmarksPanel.swift` (ZV-34): the list, its rows the notes' own (`PolkaContentsRow`, [polka-shared](polka-shared.md)).
- `PolkaRecordingBrackets.swift`: the bookmarks' brackets and marks over a row with their numbers and names on one line
  (`places(_:width:)`, E-recsaved-13), each a button that chooses its bookmark.
- `PolkaRecordingSigns.swift` (ZV-07): the plate over the segment with the flag and the cross, hidden while it sounds, and
  `PolkaRecordingNameField.swift` (ZV-32): a bookmark's name typed at its place; both stand by `RecordingWaveLayout.stands(over:width:height:)`.
- `PolkaRecordingHearing.swift`: `PolkaRecordingHearing` (`session.hearing`), the owner of the keyboard and the hints (`keys`, `hints`) and of when the iPad
  listens for them and the dots: `rest(_:)`, `wake(_:)`, by why it is away (the app, the screen).
- `PolkaRecordingKeyAction.swift`: the keys that do what a finger does on the wave: ⌘+ and ⌘− the scale, ⌘[ and ⌘] an edge at the cursor, ⌥ with an arrow
  the start to the sound beside it, with ⇧ too the end, ⌘ with an arrow the bookmarks and a row of the wave, ⌘J the cursor.
- `PolkaRecordingKeys.swift`: the pedal and Space (`PageTurnKey`) and those keys, the first responder while the screen is on top and no name is typed.
- `PolkaRecordingScreen.swift`: `PolkaRecordingScreen` (header, wave, map, bar and one `Panel` of four), `PolkaRecordingTells` on the map's line,
  `PolkaRecordingHeader` («2:54 · Бетховен» under the title, `line(length:composer:)`; «Закладки» opens their list). Out of sight it is `PolkaRecordingUnderLibrary`'s: `stands(_:)` under the library or aside.
- `PolkaRecordingMore.swift`: «•••» (ZV-31): «Закладки» where the bar has no room, «Звук записи», «Подсказки», «Материалы пьесы», details; lit while the pitch or the
  bass is not the recording's own or a hint is open.
- `PolkaRecordingMap.swift`: the whole recording on the shared `PolkaMap`, in ms: its wave and segment (`PolkaRecordingMapPicture`), the bookmarks
  as `PolkaMapPicture` sections (`over`) and flags, led to `sheet.lead(to:)`.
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
  dot under the bars, its time while dragged), `PolkaWaveLabels` (the times under a row by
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
- «Запись и вы» (ZV-27, ZV-28; #1156): `PolkaRecordingTurns.swift`, `PolkaRecordingTurns` (`session.turns`): whose turn it is of the segment and the musician's
  take (`turn`), `record`, `stop`, `hear(from:)`, `press`, `end`, `leave`; the takes are `PolkaTakes` with a list of this recording's own
  (`TakesStore.recording(_:of:)`), a segment's are those that share half of it (`takes(_:of:)`). `PolkaRecordingTurnsPanel.swift`: the panel and the capsule while recording.
- «Распознать» (ZV-38, B-119, B-153, B-154; #1156): `PolkaRecordingRecognition.swift`, `PolkaRecordingRecognition`, the screen's: what the musician knows
  (`entry`, `key`), `look` (what music-core offers; the scan server is woken, `Transcriber.wake`, 0050), `send` (only the segment), the result (`shown`, its bars worked out by `PieceCore.recordingBars` each time) with the bar that goes round
  (`choose`), `correct`, `openAsNotes`, `sendWhole`; it covers the wave and closes with `readings.closesStretch`. The views: `PolkaRecordingRecognise.swift`
  (the two ways, the panel), `PolkaRecordingWholeDialog.swift`, `Workspace/PolkaServerBlocked.swift` (what sending needs first and the way to it, a PDF's too), `PolkaRecordingReadBars.swift` (the row, the cards), `PolkaRecordingRecognitionWindows.swift`.
  `PolkaStretchReadings.swift` (`.shared`): a segment sent, its result kept with the chords of the reading before and shown by the screen that is on or told.
  The sending is `RecordingReading`'s ([polka-shared](polka-shared.md)), a result's keeping `RecordingReads`' ([platform](platform.md)).
- `PolkaRecordingShelf.swift`: the bar: Play, «Цикл», the arrows, `PolkaRecordingRegion` (the segment with its flag and cross) in the middle of the screen,
  the speed; one row from `PolkaRecordMeasure.wide`, else two. `PolkaRecordingButton.swift`: its button (`lit`, `unavailable`).
- `PolkaSpeedControl.swift`: the bar's speed, «0.75×», and its popover of five (ZV-37, `RecordingSpeed.choices`); the speed is the caller's binding, and so is
  whether it is open (E-speed-4).
- Outside the folder, because they hold numbers of time and the folder holds none but 0, 1 and 2:
  `Workspace/RecordingAttacks.swift` (`RecordingAttacks`: where sounds start by the notes heard, which show at a scale; `RecordingHumps`: those, one after another), `Workspace/RecordingWaveRows.swift` (the rows' arithmetic: a moment's row and place, a touch's moment, a segment's part of a row, the
  labels; one row of any stretch for a video's sound), `RecordingWaveLayout.swift` (above), `Workspace/RecordingSoundChoices.swift`
  (what the panel and the shelf's speed take of music-core's limits: the ranges; `RecordingSoundChange`; the
  signed number of the pitch), `Workspace/RecordingWorkKeeper.swift` (`RecordingWorkKeeper`: the recording's segments, marks
  and sound as music-core keeps them, the one reader and writer of its answer `work`: `recordingWork` read, `setRecordingSound`, and `add`, `rename`, `move`, `remove`, `restore` of a segment or mark (answered once in the piece's file, refused for a piece opened to read), asked one after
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
- The accessibility ids: `ml-wave`, `ml-recording-hint`, `ml-map`, `ml-shelf`, `ml-recording-play`, `-loop`, `-speed`, `ml-recording-hints`, `ml-recording-eq`, `ml-recording-view-keys`, `ml-recording-view-wave`, `ml-recording-keys`, `ml-recording-keys-wait`, `ml-more-materials`, `ml-region`, `ml-region-flag`,
  `ml-region-clear`, `ml-bookmarks`, `ml-recording-sound`, `ml-panel`, `ml-sound-read-only`, `ml-sound-tune`, `ml-bookmarks-row`,
  `ml-bookmarks-none`, `ml-bookmarks-unread`, `ml-recording-bookmark`, `ml-signs-flag`, `ml-signs-clear`, `ml-signs-sound`, `ml-sound-plate`, `ml-sound-previous`, `ml-sound-again`, `ml-sound-next`, `ml-sound-close`, `ml-sound-label`, `ml-recording-name`, `ml-speed-<percent>`, `ml-turns-*`, `ml-recognise-*`, `ml-read-*`; the probe names the screen `recording` with ` at= length= sel= loop=
  playing= tempo= wave= row= from= pitch= eq= bass= keys= kept= sounds= one=` (`row` the ms of a row, `from` the first that shows).
- The words: `polkaRecording.*` in `Workspace/Words/PolkaRecording.{en,ru}.json`.

## The contract others may rely on

- One owner of each state: the position, the segment, «Цикл», the speed, what changes the sound (`shaping`) and why
  the sound stopped are the player's (what sounds); what is kept of them is music-core's, read and written only by
  `RecordingWorkKeeper` («EQ» and the bass are this iPad's, `RecordingKeptBalance`); how the wave stands on the screen is `PolkaRecordingSheet`'s. The views read them as they are drawn
  and observe the session alone, which republishes the player's and the keeper's changes. A later part adds its shelf items to `PolkaRecordingShelf`, its top bar controls to
  `PolkaRecordingHeader`, its panel and strip through the frame's slots, and its marks over a row in
  `PolkaRecordingRow`, without a second copy of the segment or the position.
- The wave is not made again as the sound moves: a row's bars are `Equatable` views compared by the wave's levels (the
  same array), and only `PolkaRecordingFollowing`'s content is drawn each frame, while the sound plays on the screen (not under the library).
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder), a measure only the canvas
  gives is in `tools/polka/kit-measures.json` (`wave-*`, `record-*`).
- A limit of the sound is never written in Swift: the panel's ranges and the presets come from
  `RecordingWorkAnswer.Limits`, a change is sent as the value the player took, and a change music-core refuses is
  read back.
- Saved from this screen: the recording's sound (speed, pitch) and its bookmarks, in the
  piece's file, never for a piece opened to read; «Цикл» on this iPad. The segment is kept only when the musician's flag keeps it;
  the list and its order are music-core's, and the screen keeps no copy of it.

## The state it owns

The session: the sound's state, the wave's levels, the notice, `moves`, whether the signs were called (`signsCalled`), what a finger on the wave does
(`drawing`), the segment the notice can bring back (`taken`), the place the musician stopped at, the only writer of
`motiff.recording.place.<project>.<original>` (the library's card reads it). The bookmarks: the one named (`naming`), the one whose edges move (`led`), the one deleted last. The keeper: music-core's last answer (`work`) and whether a change waits to be saved. The
screen: which panel is open. The keyboard (`RecordingSoundingKeys`): whether it shows, its range, the notes at hand. The sheet: the scale, the scrolling, following. The bar: whether the speed's popover is open. Everything that sounds is
`RecordingPlayer`'s, the speed its `TempoSetting`'s.

## Baseline entries that protect it

None in `docs/ux-baseline.md` yet. Walk: `tests/ipad/MotiffLabScreens/PolkaRecordingUITests.swift` (landscape and
portrait; the dark theme with the pictures; the journeys `exact`, `sound` and the notes with a recording) and
`PolkaRecordingSegmentsUITests.swift` (a segment drawn, kept as a bookmark, named, chosen, renamed, removed and
brought back, the piece opened again; landscape and portrait). Speed:
`SpeedUITests.testRecordingOpen`, `testRecordingPlay`, `testRecordingTap`, `testRecordingSoundPanel`, `testRecordingSegmentsPanel`, `testRecordingSegmentPlay`,
`testRecordingZoom`, `testNotesToRecording`, `testRecordingToNotes`. Tests: `MotiffLabTests/RecordingWaveRowsTests.swift`,
`RecordingWaveLayoutTests.swift`, `PolkaRecordingSheetTests.swift`, `RecordingSoundingKeysTests.swift`, `RecordingHintsTests.swift`, `RecordingAttacksTests.swift`, `PolkaRecordingSoundsTests.swift`, `RecordingTimesTests.swift`, `PolkaRecordingSessionTests.swift`, `PolkaRecordingBookmarksTests.swift`, `PolkaRecordingTouchTests.swift` (the gesture's rules, the drawing, the cursor and the edges dragged), `RecordingEntriesTests.swift` (both on `RecordingSessionTestCase.swift`),
`PolkaRecordingTurnsTests.swift`, `PolkaRecordingRecognitionTests.swift` (with `HeardMidi.swift`, what a server would answer), `PolkaPieceMaterialsTests.swift`, `RecordingPlayerTests.swift` (why the sound stopped). Edge cases: `docs/ui-edge-cases.md`, `E-recscreen-*`, `E-recwave-*`, `E-recsaved-*`, `E-reccursor-*`, `E-recmark-*`, `E-recsound-*`, `E-receq-*`, `E-reckeys-*`, `E-rechints-*`, `E-onesound-*`, `E-recyou-*`, `E-rechear-*`.
