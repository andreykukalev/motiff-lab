// The app's marks that lie along stretches of the piece, one mark on each system a stretch touches: the trace of the
// musician's work (page-trace.ts) and the assistant's places (page-asked.ts). Laid over the pages, engraving nothing.
import { overlayMark } from "../playheads.js";
import type { TickRange } from "../page-contract.js";
import type { Run } from "../score-geometry.js";
import { state } from "./page-state.js";

/**
 * Puts one mark of the class on each run of the places where their bars are on the pages now, `padding` above and under
 * the staves, in place of those drawn before; `lay` gives a mark its place down the page. Answers how many it drew.
 */
export function placeRuns(className: string, places: readonly TickRange[], padding: number | undefined, lay: (mark: HTMLElement, run: Run) => void): number {
    for (const old of document.querySelectorAll(`body > .${className}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return 0;
    }
    const runs = joined(places.flatMap((place) => geometry.band(place.start, place.end, padding)));
    for (const run of runs) {
        const mark = overlayMark(className);
        mark.style.left = `${run.left}px`;
        mark.style.width = `${run.right - run.left}px`;
        lay(mark, run);
        mark.hidden = false;
        document.body.append(mark);
    }
    return runs.length;
}

/** The runs with those that touch or overlap on one system as one, in the order of the pages. */
function joined(runs: readonly Run[]): Run[] {
    const ordered = [...runs].sort((a, b) => a.page - b.page || a.system - b.system || a.left - b.left);
    const lines: Run[] = [];
    for (const run of ordered) {
        const last = lines[lines.length - 1];
        if (last !== undefined && last.page === run.page && last.system === run.system && run.left <= last.right) {
            last.right = Math.max(last.right, run.right);
            last.top = Math.min(last.top, run.top);
            last.bottom = Math.max(last.bottom, run.bottom);
        } else {
            lines.push({ ...run });
        }
    }
    return lines;
}
