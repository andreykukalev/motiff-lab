// Where the notes go so that the open whole-piece strip, laid over their foot, never covers the line with the cursor
// (Andrei's answer 5 of 23.12; canvas F-11): up by a system, as few as bring the line whole above the strip, so that a
// system starts at the view's top. Kept free of the DOM, so Node tests the rule (tests/shared/strip-foot.test.mjs); the
// iPad's page scrolls by it (ipad-page/page-foot.ts).

/** A system as the rule needs it, in the document's pixels: from the top of what belongs to it to its lowest ink. */
export interface FootLine {
    top: number;
    bottom: number;
}

/** What shows: where the view's top is, its height, and how much of its foot the strip covers. */
export interface FootView {
    top: number;
    height: number;
    covered: number;
}

/** Where a system starts for the view's top: where the one before it ends, so nothing of its own is cut. */
function startOf(lines: readonly FootLine[], index: number): number {
    return index === 0 ? lines[0].top : Math.min(lines[index - 1].bottom, lines[index].top);
}

/**
 * The view's new top for the line `at` of `lines` (a page's systems, top to bottom) to stand whole above the strip; null
 * where it already does, or where it is not in view at all. The line itself is never taken past the view's top.
 */
export function clearOfFoot(lines: readonly FootLine[], at: number, view: FootView): number | null {
    const line = lines[at];
    if (line === undefined || view.covered <= 0 || line.top >= view.top + view.height || line.bottom <= view.top) {
        return null;
    }
    const least = line.bottom - (view.height - view.covered);
    if (least <= view.top) {
        return null;
    }
    for (let index = 0; index <= at; index += 1) {
        const start = startOf(lines, index);
        if (start >= least) {
            return start;
        }
    }
    return startOf(lines, at);
}
