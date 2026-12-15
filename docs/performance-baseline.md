# Interface speed: how it is measured, and 1.19's baseline

Status: current, 2026-12-15. New; the budgets themselves are in [`performance.md`](performance.md) (0041, PR #997).

The speed tests time the actions of `performance.md`'s table on the iPad simulator of the `iPad` workflow, several times
each, and print one line per action with its budget. For 1.19 they are a baseline: an action over its budget is reported,
never failed. For 2.0 the same run with `speed_enforce` fails on any action over its budget.

## Running them

From the Actions tab: **iPad → Run workflow**, the branch (`develop` for the baseline), tick **speed_test** and nothing
else (the walk and the switch test take the same Mac for half an hour each). Tick **speed_enforce** as well to fail the
run on a budget (2.0). From a terminal:

```bash
gh workflow run ipad.yml --ref develop -f speed_test=true                       # a baseline: nothing fails on a budget
gh workflow run ipad.yml --ref develop -f speed_test=true -f speed_enforce=true # 2.0: a budget broken fails the run
```

The step «Time the interface» runs `MotiffLabScreens/SpeedUITests` in the `Screens` scheme with
`TEST_RUNNER_SPEED_TEST=1` (and `TEST_RUNNER_SPEED_ENFORCE=1`); the tests skip themselves without it, so the walk, the
screenshots and every pull request's compile of the walk never run them. About 20 minutes after the build (nine tests,
each launching the app; three fill a library of 201 pieces first); the step stops at 45. The SPEED lines are in the run's
summary and in its log. On a Mac by hand, from `src/ipad/App` after `xcodegen`:

```bash
TEST_RUNNER_SPEED_TEST=1 xcodebuild test -project MotiffLab.xcodeproj -scheme Screens \
  -destination 'platform=iOS Simulator,name=<an iPad simulator>' -only-testing:MotiffLabScreens/SpeedUITests | tee speed.log
awk -f ../../../tests/ipad/speed-hitches.awk speed.log
```

`TEST_RUNNER_SPEED_REPEAT=<n>` changes the repetitions (5).

## Reading the lines

```
SPEED <action> <median> <p90> budget <limit> <ok|over|unmeasured> worst <worst> n <count> by <app|test|xctest>
SPEED-FLOOR <screen>[.tap] <median ms> <p90 ms>
SPEED-GAP <action> budget <limit>: <what the app must mark>
SPEED-MISS <action> <repetition>: not done in time
```

- Milliseconds, except scrolling: milliseconds of hitches per second of motion (Apple's hitch time ratio). The verdict is
  the 90th percentile's; the median is the upper middle, as the switch test has always taken it.
- `by app`: the app's own clock (the Debug probe's phases, today only the view switch). `by test`: the test's clock,
  from the tap until XCTest sees what proves the action done; every look is a query of the app, so no such timing is
  finer than the screen's `SPEED-FLOOR` (one query), and a timed tap holds XCTest's own making of a tap too
  (`SPEED-FLOOR score.tap`, a tap where nothing stands): together often more than 100 ms. `by xctest`: XCTest's scroll signposts, for the
  finger's drag (`.dragging`) and the coasting after it (`.deceleration`), which only XCTest prints;
  `tests/ipad/speed-hitches.awk` turns them into SPEED lines and, with `speed_enforce`, fails the step on them. The simulator
  prints only a scroll's duration, no hitches: those are a `SPEED-GAP` for the iPad.
- The simulator runs on the Mac: its numbers guard against getting slower, the iPad is the judge (`performance.md`).

## What is measured

The harness, `tests/ipad/MotiffLabScreens/Speed.swift`, knows no screen: the budgets, the clock, the polling, the
statistics and the lines. The journeys, `SpeedUITests.swift` and `SpeedJourneys.swift`, are 1.19's screens, kept thin;
they are rewritten for 2.0's screens in stage 1, the harness stays.

| Action | Test | Budget | Clock | Done when |
| --- | --- | --- | --- | --- |
| `open-piece.library201` | `testOpenFromLibrary` | open a piece | test | the probe has the new piece's notes `ready` (after the notes show: an upper bound) |
| `panel.library201` | `testOpenFromLibrary` | panel | test | the library's panel shows its search, 201 pieces |
| `library-scroll.library201.*` | `testLibraryScroll` | scrolling | xctest | a flick up the panel's list of 201 pieces |
| `library-search.library201` | `testLibrarySearch` | search, per key | test | the field shows each key; «Ничего не нашлось.» after a key that finds nothing |
| `library-search-clear.library201` | `testLibrarySearch` | tap | test | the pieces back after «Очистить поиск» |
| `score-scroll.*` | `testScoreScroll` | scrolling | xctest | a flick up the notes as one document («Лентой») |
| `page-turn.*` | `testPageTurn` | scrolling | xctest | a flick that turns a view («По страницам») |
| `panel.more`, `.view`, `.mode`, `.settings`, `.library`, `.insights` | `testPanels` | panel | test | the panel's content: «Все настройки», «Вид страницы», the modes, the Settings sheet, the search, a fact's «Попробовать» |
| `view-switch.pdf.shown`, `.notes.shown` | `testViewSwitch` | view shown | app | the probe's phases, as SwitchUITests reads them |
| `view-switch.pdf.live`, `.notes.live` | `testViewSwitch` | view live | app | as above |
| `rotation` | `testRotation` | rotation | test | the window turned, the top strip laid out again, the notes `ready` |
| `play.state` | `testPlay` | Play | test | the probe says it plays |
| `pause` | `testPlay` | tap | test | the probe says it stopped |

The switch test (`SwitchUITests`, `switch_test`) prints the same `view-switch-<tag>.*` lines for its 40 switches.

## Needs a signpost in the app (stage 1)

What a test cannot time without a mark in the app, an `os_signpost` interval read by `XCTOSSignpostMetric` (or a phase
of the probe); each is a `SPEED-GAP` line in the run:

- A visible answer to a tap within 100 ms: finer than a test's query (`tap`).
- A panel's first frame at once (`panel.first-frame`): XCTest sees a panel only once its content is in the
  accessibility tree.
- A page turned within 100 ms (`page-turn`): the view of the notes in view is not in the probe.
- No blank frame while rotating (`rotation.blank-frame`).
- Play to sound within 100 ms (`play.sound`): the probe knows the player's state, not the first buffer played.
- 120 frames a second on ProMotion (`score-scroll.120hz`): the simulator has no ProMotion.
- Dragging the selection's handles, the pencil and a panel without hitches: not a scroll view, so no UIKit signposts.
- The notes on screen when a piece opens: the probe's `ready` comes after the marks and phrases are loaded too.

## 1.19's baseline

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
