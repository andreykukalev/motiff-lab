# Interface speed: budgets and how they are kept

Andrei, 2026-12-15: speed is close to the most important non-functional requirement of the app. A scroll that jerks or
a window that takes a second to open drives the musician away (0041, decision 6). This file holds the budgets every
screen of version 2.0 meets and how they are measured. No version is tagged while a budget is broken.

## Budgets

On the iPad. In the workflow's simulator the same measurements guard against getting slower; the iPad is the judge.

| Action | Budget |
| --- | --- |
| A visible answer to any tap | within 100 ms |
| Scrolling the notes, the continuous score, the library; dragging handles, the pencil, a panel | no hitches: hitch time under 5 ms per second of motion (Apple's "good"); 120 frames a second on ProMotion |
| A panel, sheet or popover | first frame at once, beside notes as soon as they are laid out for it, its content within 150 ms; motion by the kit's tokens |
| Turning a page or half a page | within 100 ms |
| Opening a piece from the library | notes on screen within 1 s |
| Switching the piece's view (notes, PDF, recording) | shown within 300 ms, answering touches within 1 s (1.19: 0.25 s and 3.8 s in the simulator) |
| Rotating the iPad | the new layout within 500 ms, no blank frame |
| Play | sound within 100 ms |
| Searching a library of 200+ pieces | results within 100 ms of each key |

## How

- The main thread only draws and takes touches. music-core calls, Verovio's engraving, reading files and recognition
  run off it; the screen shows what it has and fills in, never waits blank.
- Everything over the notes (the selected place, the sound position, marks, answers) is a layer of its own, redrawn
  without engraving the notes again. An engraving is kept until the notes or the width change.
- The score page (its WKWebView) is made once for a piece and lives while the piece is open; a view switch or a panel
  never makes it again.
- Lists are lazy; a hidden panel is not built; a panel's heavy data is prepared while the musician picks the place, so
  the panel opens with it.
- Each action in the table is marked with `os_signpost` intervals in the app. The iPad workflow runs speed tests on
  them and on scrolling (XCTest's signpost and hitch metrics) and compares with the budgets; the version note lists the
  numbers. Andrei feels the main actions on his iPad when he goes through the milestone's acceptance tests.
