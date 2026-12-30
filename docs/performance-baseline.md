# Interface speed: how it is measured, and 1.19's baseline

Status: current, 2026-12-16; 2.0 stage 1's journeys on the app's own signposts (below). The budgets themselves are in
[`performance.md`](performance.md) (0041, PR #997).

The speed tests time the actions of `performance.md`'s table on the iPad simulator of the `iPad` workflow, several times
each, and print one line per action with its budget. For 1.19 they were a baseline on the test's clock: an action over its
budget was reported, never failed. For 2.0 they time the app's own marks, and the run with `speed_enforce` fails on any
action over its budget.

## Running them

From the Actions tab: **iPad → Run workflow**, the branch, tick **speed_test** and nothing else (the walk takes the same
Mac for half an hour). Tick **speed_enforce** as well to fail the run on a budget (2.0). From a terminal:

```bash
gh workflow run ipad.yml --ref <branch> -f speed_test=true                       # numbers only: nothing fails on a budget
gh workflow run ipad.yml --ref <branch> -f speed_test=true -f speed_enforce=true # 2.0: a budget broken fails the run
```

The step «Time the interface» runs `MotiffLabScreens/SpeedUITests` in the `Screens` scheme with
`TEST_RUNNER_SPEED_TEST=1` (and `TEST_RUNNER_SPEED_ENFORCE=1`); the tests skip themselves without it, so the walk, the
screenshots and every pull request's compile of the walk never run them. Eleven tests, each launching the app; three fill
a library of 201 pieces first (`-ml-screens-copies`). The step stops at 45 minutes. The SPEED lines are in the run's
summary and in its log. On a Mac by hand, from `src/ipad/App` after `xcodegen`:

```bash
TEST_RUNNER_SPEED_TEST=1 xcodebuild test -project MotiffLab.xcodeproj -scheme Screens \
  -destination 'platform=iOS Simulator,name=<an iPad simulator>' -only-testing:MotiffLabScreens/SpeedUITests | tee speed.log
awk -f ../../../tests/ipad/speed-hitches.awk speed.log
```

`TEST_RUNNER_SPEED_REPEAT=<n>` changes the repetitions (5). The workflow's `switch_test` has nothing to run in 2.0 until
the PDF view comes back (stage 6): SwitchUITests went with the old interface.

## Reading the lines

```
SPEED <action> <median> <p90> budget <limit> <ok|over|unmeasured> worst <worst> n <count> by <app|xctest>
SPEED-GAP <action> budget <limit>: <what the app or the simulator cannot time>
SPEED-MISS <actions> <repetition>: not done in time
```

- Milliseconds, except scrolling: milliseconds of hitches per second of motion (Apple's hitch time ratio). The verdict is
  the 90th percentile's (nearest rank); the median is the upper middle.
- `by app` (2.0): the app's own clock, an `os_signpost` interval of `PolkaSpeed` (subsystem `lab.motiff`, category
  `speed`, `Platform/PolkaSpeed.swift`), begun where the action is taken and ended where its answer is drawn.
  XCTest records it (`XCTOSSignpostMetric`) and prints `measured [Duration (<signpost>), s] … values: […]`; the test
  announces each with `SPEED-SIGNPOST <action> <signpost> budget <ms>` and `tests/ipad/speed-hitches.awk` turns it into
  a SPEED line. No such number holds XCTest's own making of a tap (about 630 ms in 1.19, below).
- `by xctest`: XCTest's scroll signposts, for the finger's drag (`.dragging`) and the coasting after it
  (`.deceleration`), announced with `SPEED-HITCHES <action> budget <ms per s>`. The simulator prints only a scroll's
  duration, no hitches: the awk makes those a `SPEED-GAP` for the iPad, not an `unmeasured` failure.
- With `speed_enforce` the awk fails the step on a number over its budget or announced and never printed
  (`unmeasured`); a test whose journey breaks fails the step either way.
- The simulator runs on the Mac: its numbers guard against getting slower, the iPad is the judge (`performance.md`).

## 2.0 stage 1

The harness, `tests/ipad/MotiffLabScreens/Speed.swift`, knows no screen; the journeys, `SpeedUITests.swift`, go through
the screens of «Полка» in landscape (portrait where the budget is about it). Each action is timed 5 times.

| Action | Test | Budget | Signpost: from … to … | Median | p90 | Verdict |
| --- | --- | --- | --- | --- | --- | --- |
| `open-piece.library201` | `testOpenFromLibrary` | open a piece, 1000 ms | `open-piece`: a row tapped in «Все пьесы» to the first pages drawn | 1184 | 1271 | over |
| `library.first-frame.library201` | `testOpenFromLibrary` | tap, 100 ms | `library.first-frame`: the library's screen appearing after «Библиотека» to its first frame | 56 | 68 | ok |
| `library-search.library201` | `testLibrarySearch` | search, 100 ms per key | `library-search`: a key typed to the list made again and drawn | 31 | 58 | ok |
| `library-scroll.library201.*` | `testLibraryScroll` | scrolling, 5 ms/s | XCTest's scroll signposts (simulator: SPEED-GAP) | — | — | SPEED-GAP |
| `tap.notes` | `testTap` | tap, 100 ms | `tap`: a tap on the notes to the sound's start drawn | 0 | 0 | ok |
| `speed-popover.land`, `.port` | `testSpeedPopoverLandscape`, `…Portrait` | panel, 150 ms | `speed-popover.first-frame`: the tempo's number to the speed's popover's first frame (was `panel.speed.*`, `panel.first-frame`, when «Скорость» was a panel) | 27 / 27 | 74 / 31 | ok |
| `panel.more` | `testMore` | panel, 150 ms | `panel.first-frame`: «Ещё» to its popover's first frame | 9 | 10 | ok |
| `page-turn.button` | `testPageTurn` | page turn, 100 ms | `page-turn`: «Следующая страница» to the pages in view reported | 2 | 3 | ok |
| `play.sound` | `testPlay` | Play, 100 ms | `play.sound`: Play to the player playing | 17 | 23 | ok |
| `rotation` | `testRotation` | rotation, 500 ms | `rotation.blank-frame`: the screen's new shape to the notes back at the place in view | 164 | 209 | ok |
| `score-scroll.*` | `testScoreScroll` | scrolling, 5 ms/s | XCTest's scroll signposts, «Лентой» (simulator: SPEED-GAP) | — | — | SPEED-GAP |

Run: 49703293869 (2026-12-16, `claude/v20-s1-speedfix` at 5e485f3a), iPad Pro 13-inch (M5) simulator, milliseconds.
Every action is within its budget but opening a piece: 1.18 s against 1 s (1.19: about 6.8 s). Its phases (the probe's
`SPEED-PHASES open-piece`): the piece read and engraved by 150 ms, the screen made by 190 ms on the score page loaded
before (`ScorePageSpare`), the pages handed to it by 240 ms and laid out by 420 ms, then about 550 ms put down to
WebKit's drawing, the pages on the screen at about 1.18 s. Drawing only the pages in view (`content-visibility`) moved
nothing on the simulator (run 49695492277): the 550 ms were the accessibility tree («Opening a piece, #1229», below).
Whether the iPad opens within the second is its check before the stage's tag.

What no test times here, each a `SPEED-GAP` line: the first sound heard after Play (`play.first-buffer`: the mark ends
as the player plays); a page turned by a swipe or a pedal (`page-turn.swipe`: turned in the page
itself, no mark from their start); a blank frame while turning (`rotation.frames`: the iPad's screen); 120 frames a second
on ProMotion (`score-scroll.120hz`); dragging the place's handles, the pencil and a panel's edge (`drag`: no scroll view,
no hitch marks); scrolling's hitches in the simulator. The view switch (notes, PDF, recording) has no view to switch to
until stage 2 (notes and recording, below) and stage 6 (PDF). These are the iPad's check before the stage's tag (`performance.md`).

## 2.0 stage 2

The recording's screen (`Workspace/PolkaRecording`) adds three journeys on the same marks, not run yet (no number
here until the iPad workflow has run them): `open-piece.recording` (`testRecordingOpen`: the recording's line tapped
in the library to Play able to answer, 1000 ms; the wave of a recording never opened before comes when its levels are
read, a `SPEED-GAP` line), `play.sound.recording` (`testRecordingPlay`: Play to the recording's player playing, 100 ms;
the mark begins and ends within the press, as the player answers in it: it ends when the sound is scheduled on the
player's node, not at the first sound heard, which is the iPad's own check, `play.first-buffer.recording`) and `tap.wave` (`testRecordingTap`: a touch of
the wave to the frame that draws the sound there, 100 ms). The sound's line is drawn each frame while the recording
plays, by a `TimelineView` that makes none of the wave's bars again: its frames are the iPad's check
(`recording.position-frames`, Instruments).

Part 2 of the screen (the wave drawn close, «Звук записи», the notes and the recordings of one piece) adds four more,
not run yet either: `panel.recording-sound` (`testRecordingSoundPanel`: the shelf's «Звук» to the panel's first frame,
150 ms; its content is music-core's answer, read as the screen appears, so the first frame holds it), `zoom.step`
(`testRecordingZoom`: «Растянуть запись» to the wave drawn at the new scale, mark `zoom`, 100 ms; the pinch is no
scroll view and has no hitch marks, a `SPEED-GAP` line, the iPad's check), `view-switch.to-recording`
(`testNotesToRecording`: a recording chosen among the materials to its Play able to answer, mark `view-switch`,
1000 ms) and `view-switch.to-notes` (`testRecordingToNotes`: the notes chosen to the notes back on the screen, the same mark
and budget; the notes' page lives under the recording, so nothing is engraved again).

The saved segments (lane segments) add two, not run yet either: `panel.recording-segments`
(`testRecordingSegmentsPanel`: the shelf's «Отрезки» to the panel's first frame, 150 ms; the list is music-core's
answer, read as the screen appears, so the first frame holds it) and `play.sound.segment` (`testRecordingSegmentPlay`:
a touch of a saved segment's row to the recording's player playing it, the mark and the 100 ms of Play).

A recording that comes from outside (stage 2, lane E) adds two, not run yet either: `intake.choice`
(`testIncomingSoundToItsChoice`: a sound's file handed to the app until «Добавить запись» asks where it goes, mark
`intake-choice`, 150 ms as a dialog with its content; the file's protection and length were read inside it until
#1283) and
`video.first-wave` (`testVideoSoundToItsFirstWave`: «Звук из видео» shown until the first of the video's wave is
drawn, the mark of the same name, 1000 ms; the wave of a long video grows after it, 20 seconds of sound at a time,
and the dialog's own first frame does not wait for it). The video comes as the app is launched
(`-ml-screens-incoming`), so each repetition launches the app again and the launch is outside the mark; the sound did too until
24 December (below). The two
budgets are proposed here, not in `docs/performance.md`: Andrei's to confirm. The stretch written at the end
(`AVAssetExportSession`) has no mark: its time is the length of the stretch, and the dialog says «Добавляется…».

Run: 50209355878 (2026-12-18, `develop` at 5a20e2a4, walk and speed test together), iPad Pro 13-inch (M5)
simulator, milliseconds. The stage-1 actions measured again sit within a few milliseconds of stage 1's numbers.

| Action | Test | Budget | Median | p90 | Verdict |
| --- | --- | --- | --- | --- | --- |
| `open-piece.recording` | `testRecordingOpen` | open a piece, 1000 ms | 58 | 62 | ok |
| `play.sound.recording` | `testRecordingPlay` | Play, 100 ms | 10 | 12 | ok |
| `tap.wave` | `testRecordingTap` | tap, 100 ms | 5 | 6 | ok |
| `zoom.step` | `testRecordingZoom` | 100 ms | 13 | 13 | ok |
| `panel.recording-sound` | `testRecordingSoundPanel` | panel, 150 ms | 19 | 22 | ok |
| `panel.recording-segments` | `testRecordingSegmentsPanel` | panel, 150 ms | 13 | 15 | ok |
| `play.sound.segment` | `testRecordingSegmentPlay` | Play, 100 ms | 5 | 8 | ok |
| `view-switch.to-recording` | `testNotesToRecording` | 1000 ms | 41 | 46 | ok |
| `view-switch.to-notes` | `testRecordingToNotes` | 1000 ms | 39 | 44 | ok |
| `intake.choice` | `testIncomingSoundToItsChoice` | 150 ms (proposed) | 1310 | 1357 | over |
| `video.first-wave` | `testVideoSoundToItsFirstWave` | 1000 ms (proposed) | 1301 | 1461 | over |
| `open-piece.library201` | `testOpenFromLibrary` | open a piece, 1000 ms | 1213 | 1249 | over (stage 1's, unchanged) |

Two of the stage's own actions are over their proposed budgets. `intake.choice` measures a sound's file handed to the
app at its launch until «Добавить запись» shows; inside it the file's protection and length are read by AVFoundation
(`RecordingIntake.check`), the first media read of a freshly launched app on the simulator. `video.first-wave` is the
same for a video's first wave.

Timed by parts in #1283 (run 51596516424, a debug build, each part in a fresh test process): the first question to
AVFoundation about a file 323 ms, the next 1 ms; the length 36 ms; the dialog's own first building about 60 ms after its
parts' 130 ms. Of a video's wave with AVFoundation already asked, 150 to 210 ms: our sum over the first 20 seconds of
samples 115 ms of them, the system's decoding 1 to 8 ms. Since then the dialog shows at once and the file is looked at
behind it (E-intake-11), and the samples are summed by Accelerate.

## Opening a piece, #1229 (build 1.26)

`open-piece.library201` was 1146 ms at 1.22 (run 50307224336) and 1286 at 1.25 (run 51443420338). Where it went:

- About 550–600 ms of both, right after the pages were laid out: WebKit describing every sign of Verovio's pages (some
  thousands of elements) for the accessibility tree, on the page's one thread, so the paint and the app's next calls
  waited. Someone must ask for the tree: VoiceOver and its like, or a UI test, whose every query of the probe while the
  piece opens is such an ask. An iPad with none of them never paid it. Measured in WebKitGTK 2.52 on the same page and
  piece: a walk of the tree 1.1–2.3 s with the page stopped for 550–620 ms at a stretch; with `#pages` `aria-hidden`,
  no stop over 95 ms (those are the page's own layout). The app does not need that tree: `PolkaPieceNotes` reads the notes.
- About 60 ms: the first pages laid out twice, as «Лентой» by `show` and as chosen by `pageView` after it. The page is
  told its view first now.
- The rest between 1.22 and 1.25: 10–20 ms more until the pages are handed over, and the answer of `show` waiting for
  queries of the same tree, which come at random (1 to 219 ms).

After both changes, run 51489413481 (2026-12-24, `claude/v20-open-faster` at d948d6c8, the same simulator): median 620,
p90 and worst 747 of 5 (615 to 747), within the budget. From `pageview` to the paint it is now 43–188 ms, where it was
614–709, which confirms on the simulator what WebKitGTK showed. In one repetition of five the mark ended 13 ms before
the paint (`land@747`, `painted@760`). For an iPad with no VoiceOver only the second change counts, about 60 ms: its own
time to open was always below these simulator numbers by what the queries cost, and stays its check before the tag.

## The speed's popover at its first opening (build 1.26)

`speed-popover.land` was over its budget at 1.26 by one value of five, the first (203 ms in run 51489413481, 171 in
51501179014; the median 32–33, as at 1.25), with a line «not done in time» for repetition 1. XCTest runs the measured
block once more than asked and leaves the first run out. In both runs that first run's tap opened no popover (the
`SPEED-MISS`), so the first value counted was the app's first opening, with its fonts, its slider and its scroll view made
for the first time. At 1.25 the first run opened it (its log shows the content found after 2.4 s, against 1.2 s in the
others), so the first opening was left out. The popover itself changed little between them (− and + in it in a third of
the screen, VoiceOver's words). The tap that opened
nothing was the test's own, not a lost touch: XCTest's `tap()` of the tempo pressed − (the shelf read 95 % after it, run
51532778503), while a finger at the number's middle opened the popover 10 times of 10, 6 of them as soon as the sound was
loaded. The test touches the middle now, and since #1262 the run
XCTest leaves out opens nothing, so the first opening is counted. Before #1262, in
run 51532778503, the first opening took 212 ms in landscape and 1051 in portrait, the others 26 to 35.

What the first opening makes (#1262; the parts laid out and drawn one by one in a fresh app, run 51546832494, the first time
against the second): the slider 140 ms against 9, the first list (`Menu`) and the ramp's four 104 + 44 + 32 against 13 + 7 +
14, the switch 61 against 7, the presets 23 against 8. No one of them is the cause, so none is left out: the popover is
made once a run behind the paper as soon as the first piece's notes are on the screen, as a rule while its sound still loads
(`PolkaMadeAhead`, `PolkaPieceSpeedAhead`, since 1.30 `PolkaPieceTempoAhead`). Measured once with that (run 51560481606): the first opening took 63 ms in
landscape and 50 in portrait, the others 25 to 45.
Not measured: the same work now falls once a run right after the first piece's notes appear, some 0.35 s by the parts on
the main thread, when a touch of the shelf would wait for it (`open-piece` ends before it, and its first run is left out).
Where the sound is ready before the notes, a touch of the tempo before them opens the popover as slowly as before.

## «Добавить запись» without the launch, and the whole piece's picture

Until 24 December `intake.choice` was measured in an app launched for each repetition, so its interval ran while the launch
still worked (389 median and 456 worst after #1283, against 150). `testIncomingSoundToItsChoice` (`SpeedMore.swift`) now hands the file to
an app that runs already and shows its library, each time the test asks by a Darwin notification (`RecordingSeed`,
`-ml-screens-incoming asked`); the first dialog the app ever makes is counted.

`whole-piece.picture` (`testWholePiece`, `SpeedMore.swift`) times «Вся пьеса» shown until the picture of Für Elise's 106 bars
is on the screen: until 1.29 Verovio's one page of the whole piece and its drawing by the score's page, since #1353 the drawing
alone, of the notes' own lines. The piece is opened again for each, as
the picture is kept while it is open. The budget is a view switch's 1000 ms, proposed here as `docs/performance.md` names
none.

Measured on 2026-12-24 (run 51661245074, `develop` at c5acb321, iPad Pro 13-inch (M5) simulator, five of each):

| Action | Budget | Median | Worst | Verdict |
| --- | --- | --- | --- | --- |
| `intake.choice` | 150 ms (proposed) | 40 | 164 | the first only, 14 ms over |
| `whole-piece.picture` | 1000 ms (proposed) | 846 | 860 | ok |
| `video.first-wave` | 1000 ms (proposed) | 913 | 969 | ok (median 1301 before #1283) |

164 ms is the first dialog the app ever makes, the other four took 40 to 46. Every other action of the run is within its
budget; `open-piece.library201` took 601 ms, 773 at worst.

## Milestone 01

A PDF's screen adds `page-turn.pdf100` (`testPdfPageTurn` in `SpeedPdfPages.swift`: the shelf's arrow forward in a PDF of
a hundred printed pages, two in view, to the next pages laid out and at rest in view, mark `page-turn`, 100 ms).
Measured on 2026-12-24 (run 51574529491, five turns): median 15 ms, 90th percentile and worst 37. PDFKit draws a page's
ink after that on its own threads, with no mark of its end: a `SPEED-GAP` line (`page-turn.pdf100.ink`), the iPad's own
check.

## 1.19's baseline

History: 1.19's screens and journeys, gone at the 2.0 cutover, timed on the test's clock (`by test`: from the tap
until XCTest saw the answer, with `SPEED-FLOOR` lines for XCTest's own query and tap) and the probe's phases (`by app`).

Run: [49519477033](https://github.com/andreykukalev/motiff-lab/actions/runs/49519477033) on `claude/v20-speed`
(`develop` c6b5008b, 1.19 and the two pull requests after its tag, plus this harness) · simulator: iPad Pro 13-inch (M5)
· repetitions: 5 (search: 30 keys, rotation: 10). Milliseconds.

| Action | Median | p90 | Worst | Budget | Verdict | Clock |
| --- | --- | --- | --- | --- | --- | --- |
| `open-piece.library201` | 7473 | 11213 | 11213 | 1000 ms | over | test |
| `panel.library201` | 1501 | 2013 | 2013 | 150 ms | over | test |
| `library-scroll.library201` | — | — | — | 5 ms/s | iPad only | xctest |
| `library-search.library201` | 2004 | 2104 | 2374 | 100 ms | over | test |
| `library-search-clear.library201` | 1726 | 2805 | 2805 | 100 ms | over | test |
| `score-scroll` | — | — | — | 5 ms/s | iPad only | xctest |
| `page-turn` | — | — | — | 5 ms/s | iPad only | xctest |
| `panel.more` | 1478 | 1480 | 1480 | 150 ms | over | test |
| `panel.view` | 1675 | 1691 | 1691 | 150 ms | over | test |
| `panel.mode` | 1647 | 1732 | 1732 | 150 ms | over | test |
| `panel.settings` | 1986 | 2739 | 2739 | 150 ms | over | test |
| `panel.library` | 1244 | 2478 | 2478 | 150 ms | over | test |
| `panel.insights` | 1136 | 1715 | 1715 | 150 ms | over | test |
| `view-switch.pdf.shown` | 229 | 313 | 313 | 300 ms | over | app |
| `view-switch.pdf.live` | 229 | 313 | 313 | 1000 ms | ok | app |
| `view-switch.notes.shown` | 260 | 276 | 276 | 300 ms | ok | app |
| `view-switch.notes.live` | 4243 | 4707 | 4707 | 1000 ms | over | app |
| `rotation` | 1986 | 2286 | 2313 | 500 ms | over | test |
| `play.state` | 1362 | 1387 | 1387 | 100 ms | over | test |
| `pause` | 1330 | 1344 | 1344 | 100 ms | over | test |

Floors (`SPEED-FLOOR`, median / p90 ms): score 16–23 / 16–26, score.tap 626 / 636, library 667 / 685, notes 28 / 28.

How to read it:

- A `by test` number holds XCTest's own tap (`score.tap`, about 630 ms) and its queries (the screen's floor, up to about
  670 ms in the 201-piece library). Taking them off leaves a rough time of the app's own: a panel about 0.5–1.4 s, Play
  and pause about 0.7 s, a key in the library's search about 1.3 s, a piece opened from 201 about 6.8 s (to `ready`,
  after the marks and phrases). Every one is still over its budget; only the switch's numbers (`by app`) are exact.
- Scrolling: the simulator prints how long each scroll took (dragging 0.6–1.1 s, coasting 0.9–1.9 s) but counts no
  hitches; XCTest counts them on a device. `speed-hitches.awk` therefore makes these a `SPEED-GAP` for the iPad, not an
  `unmeasured` failure; the iPad check before each stage's tag (`performance.md`) is their judge.
- 1.19 is the floor 2.0 must leave behind, not a target: stage 1's journeys replace these and run with `speed_enforce`.
