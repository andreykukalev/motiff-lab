# Code map: iPad `Playback/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `CycleControl`, `PositionTransportView` (`.swift`) are gone with it. What is said of them is history; the kept
files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Playback`.

## Files

`ClickClock`, `ClickPattern`, `CountIn`, `CountInBeats`, `CountedNote`, `CycleControl`, `EngineClicks`, `EngineRenderer`, `EngineReport`, `FocusModel`, `Instrument`, `KeptTempo`, `Metronome`, `MetronomeChoices`, `MetronomeDots`, `MetronomePill`, `PlaybackEngine`,
`PlaybackPosition`, `PlaybackScore`, `PlaybackWords`, `PlacesInTurn`, `Player`, `PlayheadDrag`,
`PositionTransportView`, `Practice`, `RecordingOneSound`, `RecordingPlayer`, `RecordingRun`, `RecordingScrub`, `RecordingSegment`, `RecordingSoundFile`, `RecordingSpeed`, `TakeClicks`, `TakeRecorder`, `TakeRun`, `TakeSink`, `TakeSplice`, `TakeSwitch`, `Tempo`, `TempoControl`,
`TempoRamp`, `TempoShare`, `TempoTaps` (`.swift`).

- The count-in (NT-41, IN-27): the bars counted before the notes or a take. `CountIn.swift`: which beats, how long before the
  start and at what level, pure, from music-core's bars (`origin`, `countTicks`): two bars of a meter of two or three beats, one
  of a longer one (`bars(of:)`), and from inside a bar the same length, the music on its own beat of the last; `clicks` adds a quiet one halfway where a
  beat lasts over a second; `CountInReport`, what of it is left and how fast it goes, `heard(after:)` the beat at the speaker. The notes' count belongs to the
  metronome (`Metronome.counts`: it is on and `ClickWhen` has the count); a take's to `TakeSwitch.countIn` (`motiff.countIn`, off at
  first; beside it `withSound`, «Играть со звуком»), always aloud. `CountInBeats`: the count as the top shows it, published only as the beat changes, until the music is heard (`Player.counting`
  for the notes, `TakeRun.beats` for a take). The notes' count is the engine's (`EngineMessage.start(counted:)`,
  `EngineClicks`), exact to the frame; only `Player.apply(.press)` from a stop asks for it (`counted` says otherwise),
  never the repeat, a drag or an arrow while it plays. A new place, speed or tempo during it begins it again, a pause
  lets it go. Tests: `CountInTests` (each meter, upbeat, inside a bar; the engine at 25, 70 and 150 %),
  `CountInClockTests`, `PlayerInterruptionTests`.
- `MetronomeChoices.swift`: `ClickWhen` (the count and the music, the count alone, which fades over the music's first bar, `ClickTrack.fades`, or the music
  alone) and `ClickSense` (heard and seen, either alone; `ClickTrack.heard`), one choice for every piece, kept on the iPad.
  `MetronomeDots.swift`: the beat the listener hears now, for the dots at the top: the engine stamps every beat with its frame
  (`EngineReport.beat`), the metronome's own clock is asked (`ClickClock.beat(at:)`), and both are shown late by the output's delay, so a
  dot lights with its click. Tests: `MetronomeDotsTests`.
- `TakeRun.swift`: one take from the tap to its end (`none`, `preparing`, `counting`, `recording`, `paused`): the count by the
  metronome's own `ClickClock` while it runs, else by one of the take's; the microphone begins `early` (half a second)
  before the first note, at a moment set ahead on the system's clock; `enters` is called as the first note is due; `pause` and `goOn` keep the one take; a sound the
  system stops, or a count that stands still, lets the count go, and a microphone taken away leaves a take standing. Tests: `TakeRunTests`. `TakeRecorder.swift` (brief 4.9.6): the microphone
  (`TakeMicrophone`, what `TakeRun` needs of it): it asks for it the first time, turns the audio session to recording, listens from before the count, hears another microphone on, and gives the session back
  (`EngineKeeper.soundReturned`, as `Dictation` does). `TakeSink.swift`: what it hears goes from the moment asked for into the take's file, one channel at 48 000 samples a second (`TakeSound`,
  [platform](platform.md)); `TakeSplice.swift`, pure: the stretches between two pauses made one sound with no click. Test: `TakeSpliceTests`. No view, no words, no list: `PolkaTakes`
  ([polka-piece](polka-piece.md)).
- `TakeClicks.swift` (brief 4.9.6, B-48): the click heard again with a take recorded with the metronome: a
  `ClickClock` of its own on the engine it makes (`makeEngine`), started at the take's tempo and place in its bars over the
  `ClickBar` music-core answers for the kept pattern; `TakeClick` from `Metronome.clicking` and back to a
  `ClickPattern`. No click rule here.

- The recording picked up by ear (2.0 stage 2; brief 4.13.10, B-145 to B-147), no view and no words.
  `RecordingPlayerTrouble.swift`: `RecordingFailure`, `RecordingHalt`, why it does not sound or stopped. `RecordingPlayer.swift`: one recording from its file, `AVAudioPlayerNode` → `shaping` with the player's `AVAudioUnitTimePitch` → mixer, the unit
  kept inside the type (the stage brief's decision 1). `load` (off the main thread, the engine started, so Play is
  within its budget; `failure`: `.unreadable`, `.noSound`), `length` and `heard` in whole ms (`heard` read on demand
  from the node's clock, less the latency, never published), `laps`, `tempo` (a `RecordingSpeed`: whole percents, 25–150, with the five its popover offers, `choices`), `shaping`
  (`RecordingShaping.swift`: `semitones` ±12, `cents` ±50, `tone`, `bassUp`; `connect` lays the way node → EQ → stretch → bass → mixer. `RecordingTone.swift`: the
  EQ's one number and what each side loses. `BassOctave.swift`: the low notes an octave up, pure samples in and out; `BassOctaveUnit.swift` runs it as the app's own audio
  unit; tests `RecordingShapingTests`), `lapPause` (0–3000 ms of the listener's time), `stands(_:)` (another piece on the screen), `shutdown`. It follows `PlaybackModel` with a
  millisecond for its tick: `apply(_:)` as `Player.apply` (`.press`, `.place` a touch or a mark, a cursor dragged); its steps mean what they mean to `PlaybackEngine`. The segment and «Цикл» are its own, not the
  model's (kit rules, «Цикл»): `segment`, changed only by `markStart`, `markEnd`, `nudge`, `draw`, `hold(segment:)`, and `cycle`, a state that
  starts nothing (`turnCycle`); what plays (`passage`, `plays(from:)`) is the segment from inside it, else the recording, and at its end goes
  round or stops back at its start; `playOnce` holds a stretch and plays it once with «Цикл» off (a draft's
  «Как на записи», `ScoreDraftPlaces.hearTechnique`). What a gesture sounds while the run is stopped: the model's `.scrub` a grain under the dragged cursor,
  `audition(_:)` an edge's second round (Andrei 18.12), both one buffer on the node, quiet at the next start; a grain heard to its end is no longer `aside` (`heard(aside:of:)`, E-reccursor-15). Every start is a new run (`start`: the node stopped, the stretch scheduled, played); with no
  pause the laps are queued ahead, with one a lap's end (`played`, the node's `.dataPlayedBack`, dropped for a run that
  is over) waits it (`rest`). A run's last stretch (a lap a pause follows, the file's end) has silence behind it
  (`silence`, `RecordingRun.flush`) so the stretch unit lets out the window it holds (`held`, its latency in frames
  of the file, read again with each speed, `setSpeed`), and only the silence's end is told (with no silence made, the
  stretch's own; seamless laps need none): the tail is heard at any speed, and the pause counts from the last
  frame heard (`RecordingRun.wait`; E-recloop-12, Andrei 18.12). Its own `EngineKeeper` pauses it; a route change starts the run anew (`engineChanged`).
  `halt` says why the sound stopped when the musician did not stop it (`.interrupted`, `.ended`), until the
  musician's next act on the sound: the recording's screen words it ([polka-recording](polka-recording.md)).
  `RecordingOneSound.swift` (#1453): one sound by itself, `hear(one:again:)`, `change(one:)`, `comes(again:)`, `leaveOne()` of the player: the place at its
  start, the transport playing in its silences too; `RecordingOneSoundCut`, pure, how it is cut and faded. Edge cases `E-onesound-8` to `10`.
  `RecordingSoundFile.swift`: the file opened, a stretch of it read, silence in its format.
  `RecordingSegment.swift`: the segment's rules in ms, pure (an open end, `from`, `until`, `between`, `moved`,
  `within`; step and least length 100 ms). `RecordingRun.swift`: what the node plays since its last start, pure (frames
  played → the place and the laps, the laps to queue, `heard` less what the stretch unit holds, the silence behind the
  last stretch `flush`, the pause's `wait`, frames ↔ ms). `RecordingScrub.swift`: what a gesture sounds, pure (`grain`,
  `edgeSecond`, `near`). Edge cases `E-recloop-1` to `14`, `E-reccursor-8`. Tests: `RecordingPlayerTests`, `RecordingPlayerSegmentTests`,
  `RecordingSegmentTests`, `RecordingRunTests`, `PolkaRecordingTouchTests` (`RecordingScrub`).

- `Metronome.swift`, `ClickClock.swift` (its own clock on the audio thread, a count before its bars too), `ClickPattern.swift`
  (brief 4.4.8, B-44; 2.0 stage 3): the one metronome (`Metronome.shared`), its
  tempo (the meter's beats at the speed the notes sound at, ♩ = 72 in 3/8 at 0.7× is «♪ = 101», until the musician gives it
  one of its own, a step of 1, or taps it, `TempoTaps`, also while the notes play, `followed` being theirs; `note`, a `CountedNote`, says which note a beat is), beats and click pattern (`ClickPattern`: what of the
  bar clicks, bars of clicks and of silence) kept per piece on the device (`MetronomeTempo.kept`, `keptText`; a value
  kept before the pattern reads as every beat). Where a pattern clicks is music-core's one rule
  (`Playback/ClickPattern.cs`), never worked out here: a bar of it for the metronome's own clock (`metronome.clicks`,
  `ClickBar`; silent until it is answered) and its places over the piece's bars for the engine's click with the notes
  (`playback.clicks`, `ClickTrack`, set as `Player.clicks` while the metronome runs). Both sound a place by its level
  with `ClickSound` and count the bars that click with `ClickCycle`; the engine counts the full bars begun since Play,
  round a repeated place too. `beat` is read from the audio clock when asked and never published: nothing is drawn
  again with a click.
- `PlacesInTurn.swift` (v1.17, «Слушать подряд»): places heard each once in turn through `Player.setLoop(_:from:play:once:)` with a
  pause between, owned by `ScoreWorkspace.inTurn`, followed from the reactions on `player.state` and `player.loop`
  (`followed`, the rule `step`), ended by another loop or a pause, and by the workspace's `stopInTurn` (its Stop, a touch
  of the notes, another selection, a place shown), which pauses the sound too; it gives the selection's loop back only
  while it still holds the loop (`ended`). Tests: `PlacesInTurnTests`.

- `Tempo.swift`: `TempoSetting`, the one tempo of the notes, `share`, the exact share of the piece's own (0.1 to 1.25), and the one owner of the
  loop's ramp (`ramp`, `rampNumbers`, `startRamp`, `endRamp`, `endRamp(unlessLooping:)`, `carryRamp(to:)`, `stepRamp(wraps:looping:)`); a write of
  `share` but the ramp's step ends it (E-ramp-3); a step is handed to `stepped` (`TempoRamp.Step`), which the workspace's `wire` tells
  VoiceOver. What a hand may set: `stepped(up:)`, `stepped(from:up:)` a metronome's marks, `moved(up:)` a beat, `rounded(_:)` a whole number of beats
  under a finger. `TempoReading`: the piece's tempo and where it comes from, beats at a share (`heard(at:)`, `heardText(at:)`), the
  share of a number of beats (`share(of:)`), the piece's own number corrected (`pieceStep(from:up:)`, whole quarters).
  `TempoShare.swift`: the limits of the share, its words («0.72»), and `MetronomeMarks`, the marks.
  `KeptTempo.swift`: the exact share builds 1.30 and 1.31 kept on this iPad beside the file's percent (UserDefaults `motiff.tempo.<piece>`), read until the piece is next saved; the file has it since 1.32.
  `TempoRamp.swift`: the ramp's numbers in shares (UserDefaults `motiff.tempoRamp.shares`), its steps and rounds (`steps`, `laps`), the rule
  `pace(after:)`, `Run.next`, `Player.startRamp`, and `Player.resound`: the same place sounding with the bar before it or without, the ramp going on.
  `CountedNote.swift`: the note a meter counts, from `countTicks`: its sign, its name in the words, its beats of a tempo in
  quarters; `TempoReading.counted` is the tempo's.
  `CycleControl.swift`: Цикл, held its menu (E-ramp-9). `EngineReport.swift`: the engine's reports; `laps` counts the
  wraps `Player.poll` hands on. Tests: `TempoTests`, `TempoRampTests`, `RecordingSpeedTests`.

- `Instrument.swift` (v1.9 з-1): the instruments the player sounds with, `piano` (Salamander, `tools/piano`) and `guitar`
  (a steel-string acoustic, FluidR3's samples, MIT, `tools/guitar`), and `load`, which reads one's MP3 samples and
  `<name>.json` from the folder the app copies from `src/shared/wwwroot/audio/<name>` and trims each to its attack;
  `samples`, what players read: once for the app, in an `NSCache` the system empties when memory is short (v1.12).
  Tests: `MotiffLabTests/InstrumentTests`.
- `PlaybackScore.swift`: music-core's playback score (`playback`) as the player and the Reference read it.

- `FocusModel.swift` (S3, ADR 0031 section 3): what plays for the selection (`playRange`, `updatePlayRange`), reading
  `SelectionModel`; a version's notes to hear (`versionNotes(of:in:moved:)`, kept until `forgetVersionNotes`); and who the
  page-turn keys go to while the falling notes' window is open (`placeKeys`). The place lifted off the page (Expand,
  «Крупно») and its card are gone since the window (#1415). Tests: `MotiffLabTests/FocusModelTests`.
- `PlaybackPosition.swift`: `PlaybackModel`, the Swift port of `Scripts/playback/playback-model.ts`; both run
  `tests/ipad/MotiffLabTests/Golden/playback-model.json`.
- `BarBeats.swift`: the piece's beats with their bar and beat (music-core's playback score; beats by the metre's top
  number, a pickup's as in its full bar) and its bars (`Bar`): the beat at a tick, the address of a stretch of time
  (`address(of:)`, a `BarSpan`: «0.3–4.2», «4.3–8»; `address(before:)`, whose end names a boundary) and the time an address names (`ticks(of:)`, `span(bars:)`),
  `pickupBeat` (where the pickup starts, what «0.3–4» is written with).
- `EngineRenderer.swift`: the engine on the audio thread, its messages in and its reports out, for the player and the
  Reference. `together` gives it several messages in one block, as `Player.reload` needs for other notes in place of those that play. `Player.swift`: what the views read of it; between reports the position heard is
  `PositionReport.heard`, at most `heardAhead` past the last report, so a playhead never runs on once the audio stopped (the
  background, a locked screen, a call: v1.4 r-1b); an interruption shows the transport stopped at once (the reports
  from before it dropped: `EngineRenderer.sendForgettingReports`), and Play starts an engine the system stopped (`EngineKeeper.restart`, then `running`; a
  Play it cannot start is dropped). The app gone to the background or the headphones gone pause it as an interruption
  does (`EngineKeeper`, v1.4 a-1; the Reference's too); the metronome stops in the same cases, on its own too (its
  keeper, v1.5 a-2, answer 29), and one clicking with the piece stops before the pause unlocks it
  (`Metronome.stopWithSystemPause`), not with the player's. A sound that cannot load is `soundFailed` (`problem`,
`playback.failed`, ru and en). `instrument` (v1.9 з-1) is
  what every note it plays sounds with, the piano by default: a change sends the engine that instrument's samples (read
  once for the app, `Instrument.samples`), the notes sounding ring on with theirs and the next take the new; the
  loop, the place and the transport stay. Tests: `MotiffLabTests/PlayerHeardTests`, `PlayerInterruptionTests`,
  `InstrumentTests`.

## The contract others may rely on

`Player.sound` (`PlayerSound.swift`): what of the piece sounds, one value whose change applies at once, also while
playing: `hands`, `rhythm`, `chords`, `guitar`, `voices`, `semitones`; `PlayerSound.request` is the one `playback`
request for it (`Player.notesRequest` reads it).

`PlayerSound.guitar` (v1.9 и-1): the guitar version that sounds in place of the piece's notes (`GuitarPlay`, `playback`
with "of": "guitar"), set by the guitar view with `instrument`; `voices` (`GuitarVoices` in `Practice.swift`, the pill's
«Голоса») one of its lines, only at «Мелодия и бас».

`PlayerSound.rhythm` (2.0 stage 3, «Ритм без высоты»): the hands chosen sound as their rhythm alone (`playback` with
"of": "rhythm", each hand on one pitch, music-core's `RhythmSound`); the request adds it to the hands' and the key's
fields, and a guitar version sounds as itself. Set by `PolkaRhythmModel.soundAlone`.

`PlayerSound.chords` (2.0 stage 3, «Аккорды по кругу»): the stretch whose chords sound in place of the notes (`playback`
with "of": "chords"), set by `PolkaChordRound`; no hand is asked of it, and with `rhythm` on too the chords sound.
`PlayerSound.now` (1.38, «Сыграть сразу»): the bass or the chords of a place ("of": "now") or the right hand alone, over the
hands chosen, the chords and the rhythm; set by `PolkaPlayNow`.
`PlayerSound.whole`: the piece whole, equal to the sound it starts with in the key shown (no hand alone, rhythm,
chords or guitar). `HeardWhole.swift`: whether a place's notes sounded
from its start to its end, told from the player's reports (a pause, a jump or another place ends the pass), for the work
trace's step «listen» (`PolkaWorkTrace.listens`: only while it plays `whole` and not `hearingAlone`). Tests: `GuitarViewTests`, `PolkaChordRoundTests`,
`PolkaWorkTraceTests`.

`Player.instrument`: the one switch of sound. The guitar view sets it to `.guitar` while it shows a guitar version and
back to `.piano` when it leaves; it sounds the piece's notes, a variation, notes heard alone and the scrub alike. The
engine keeps one set of samples, the last sent (`EngineMessage.samples`).

`FocusModel`: its state changes only through its methods; the play range is the selection's span, nil without one.

`PlaybackModel` follows the shared case file above, but for the iPad's own cases (`Golden/playback-model-ipad.json`): a
selection changed while Цикл plays, and `place`, the score's tap on a beat and the position put back from the PDF, which
leaves Цикл on and, outside the selection, makes a lead-in that Play plays from (answers 14 and 16, PLAY-06). Since 17.12
(kit «Курсор звука, место и что звучит», brief 6.8.4 items 4, 6 and 8) the position is the one cursor: `select` carries
how the musician changed the place (`PlaceChange`: `new` takes the cursor to the place's start, `edge` keeps it only
inside, `back` is the way back or a step undone, the cursor where it stood; `kept`, the rule above, for a change no step of theirs
made), the transport as it was, so playing plays on from there; and the black playhead let go outside the selection
with Цикл on leaves Цикл on as a lead-in (`release`), before it playing into it, after it on while the loop waits. The
roll's taps stay `seek` (T12, Цикл off outside the selection). The rest: not recorded yet.

## The state it owns

`FocusModel`: `playRange`, `placeKeys` and the version's notes to hear ([ADR 0031](../../architecture/adr/0031-ipad-score-modules.md),
the note of S3).

`TempoSetting`: the pace and the ramp, ended by `Player.apply`/`applyLoop` looping another passage (E-ramp-4). `Player.instrument`, `sounding` (whose samples the engine has); `Instrument` the samples once read, for the app. The selection, Цикл and the lead-in (`Player`, written only from the model's
decisions, the lead-in also ended in `poll` once the position reaches the selection). `RecordingPlayer`: the
recording's segment, «Цикл», place, speed, pitch and pause between laps; nothing of it is saved there (the
project file is stage 2's lane «format»). The rest: not recorded yet.

## Baseline entries that protect it

UX baseline: `PLAY-01` to `PLAY-06`. Quality ratchet: `PlaybackEngine.swift` file_length and `handle`
cyclomatic_complexity.
