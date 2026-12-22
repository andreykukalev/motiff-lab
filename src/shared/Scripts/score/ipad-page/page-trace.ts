// The trace of the musician's work in the notes (brief 4.3.16, 7.34; canvas B-106): a dotted line under each stretch
// where work went on, shown only while the musician asks for it, never a standing layer of the sheet. It is the app's
// layer, never part of the engraving: lines laid under the systems (Web/score.css `.work-trace`), placed again whenever
// the pages are laid out and engraving nothing. Swift's PolkaWorkTrace owns the places (the piece's path memory and the
// takes kept on the iPad) and what is said of each; this only draws one line under each system a place touches, two
// places that meet on a system as one line. No count, no state of a place: only where. Hidden while sight-reading.
import { overlayMark } from "../playheads.js";
import type { PageCommands, TickRange } from "../page-contract.js";
import type { Run } from "../score-geometry.js";
import { state } from "./page-state.js";

const TRACE_CLASS = "work-trace";

let shown: TickRange[] = [];

/** The stretches worked at, in the piece's ticks; none takes the trace away. Answers how many lines it drew. */
export function trace({ places }: Parameters<PageCommands["trace"]>[0]): number {
    shown = places ?? [];
    return placeTrace();
}

/** Draws the lines where their bars are on the pages now, under the staves and the ink of their system; none in focus. */
export function placeTrace(): number {
    for (const old of document.querySelectorAll(`body > .${TRACE_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null || state.focus) {
        return 0;
    }
    const lines = joined(shown.flatMap((place) => geometry.band(place.start, place.end, 0)));
    for (const line of lines) {
        const element = overlayMark(TRACE_CLASS);
        element.style.left = `${line.left}px`;
        element.style.top = `${line.bottom}px`;
        element.style.width = `${line.right - line.left}px`;
        element.hidden = false;
        document.body.append(element);
    }
    return lines.length;
}

/** The runs with those that touch or overlap on one system as one, in the order of the pages. */
function joined(runs: readonly Run[]): Run[] {
    const ordered = [...runs].sort((a, b) => a.page - b.page || a.system - b.system || a.left - b.left);
    const lines: Run[] = [];
    for (const run of ordered) {
        const last = lines[lines.length - 1];
        if (last !== undefined && last.page === run.page && last.system === run.system && run.left <= last.right) {
            last.right = Math.max(last.right, run.right);
            last.bottom = Math.max(last.bottom, run.bottom);
        } else {
            lines.push({ ...run });
        }
    }
    return lines;
}
