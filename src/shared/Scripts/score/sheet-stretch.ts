// What of the piece the screen shows and where the notes go for a stretch of it to show: the frame of the piece's map over the
// shelf (kit rules, «Карта пьесы»; canvas NT-08). The frame and the sheet move together: a line of the notes is as much of the
// piece as its music, and the gap under it belongs to it, so the frame never stands still while the sheet moves nor the other
// way round. Kept free of the DOM, so Node tests the rule (tests/shared/sheet-stretch.test.mjs); the iPad's page measures and
// scrolls by it (ipad-page/page-sheet-view.ts).

/** A stretch of the piece, in ticks. */
export interface Stretch {
    start: number;
    end: number;
}

/** What the screen shows: the stretch from the view's top to its foot, and in `from`…`to` the lines read there. */
export interface SheetView extends Stretch {
    from: number;
    to: number;
}

/**
 * A line of the notes: its music, where its staves are, in the document's pixels, and `from`, where the view's top is as the
 * line comes first (its page's own top for a page's first line, so that a title above it is of it).
 */
export interface SheetLine extends Stretch {
    top: number;
    bottom: number;
    from: number;
}

/** Pages one over another, or a view of the row: its lines from the top down. Two pages side by side are one line, read across. */
export type SheetLines = readonly SheetLine[];

/** Where the line's part of the sheet ends: where the next begins, for the last its own foot. */
function foot(lines: SheetLines, index: number): number {
    return Math.max(lines[index + 1]?.from ?? lines[index].bottom, lines[index].from + 1);
}

/** The place in the piece a height of the sheet is at, past an end the end itself. */
function tickAt(lines: SheetLines, y: number): number {
    const index = lines.findIndex((_, each) => foot(lines, each) > y);
    if (index < 0) {
        return lines[lines.length - 1].end;
    }
    const { from, start, end } = lines[index];
    const into = (y - from) / (foot(lines, index) - from);
    return start + (end - start) * Math.min(Math.max(into, 0), 1);
}

/** The stretch the view from `top` to `bottom` shows; null with no lines. */
export function stretchIn(lines: SheetLines, top: number, bottom: number): Stretch | null {
    return lines.length === 0 ? null : { start: tickAt(lines, top), end: tickAt(lines, bottom) };
}

/** The view's top for the stretch it shows to start at `tick`; null with no lines. */
export function topOf(lines: SheetLines, tick: number): number | null {
    if (lines.length === 0) {
        return null;
    }
    const index = Math.max(lines.filter((line) => line.start <= tick).length - 1, 0);
    const { from, start, end } = lines[index];
    const into = end > start ? (tick - start) / (end - start) : 0;
    return from + (foot(lines, index) - from) * Math.min(Math.max(into, 0), 1);
}

/** The music of the lines read between `top` and `bottom`: those with half their staves in view, or, where none has, the one with the most. */
export function linesRead(lines: SheetLines, top: number, bottom: number): Stretch | null {
    const shares = lines.map((line) => (Math.min(line.bottom, bottom) - Math.max(line.top, top)) / Math.max(line.bottom - line.top, 1));
    const most = Math.max(...shares);
    const read = lines.filter((_, index) => shares[index] >= Math.min(most, 0.5));
    return read.length === 0 ? null : { start: Math.min(...read.map((line) => line.start)), end: Math.max(...read.map((line) => line.end)) };
}
