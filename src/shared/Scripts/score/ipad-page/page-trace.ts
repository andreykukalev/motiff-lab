// The trace of the musician's work in the notes (brief 4.3.16, 7.34; canvas B-106): a dotted line under each stretch
// where work went on, shown only while the musician asks for it, never a standing layer of the sheet. It is the app's
// layer, never part of the engraving: lines laid under the systems (Web/score.css `.work-trace`), placed again whenever
// the pages are laid out and engraving nothing. Swift's PolkaWorkTrace owns the places (the piece's path memory and the
// takes kept on the iPad) and what is said of each; this only draws one line under each system a place touches, two
// places that meet on a system as one line. No count, no state of a place: only where. Hidden while sight-reading.
import type { PageCommands, TickRange } from "../page-contract.js";
import { placeRuns } from "./page-runs.js";

const TRACE_CLASS = "work-trace";

let shown: TickRange[] = [];

/** The stretches worked at, in the piece's ticks; none takes the trace away. Answers how many lines it drew. */
export function trace({ places }: Parameters<PageCommands["trace"]>[0]): number {
    shown = places ?? [];
    return placeTrace();
}

/** Draws the lines where their bars are on the pages now, under the staves and the ink of their system. */
export function placeTrace(): number {
    return placeRuns(TRACE_CLASS, shown, 0, (line, run) => {
        line.style.top = `${run.bottom}px`;
    });
}
