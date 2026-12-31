// «Вся пьеса» (canvas B-07, P-06; brief 4.7.13): the lines of the notes on the screen, small, in columns one after another
// (#1353), and where each bar lies then and its time across it, so the musician's marks and the sound are laid over the
// picture and a touch finds its bar (PolkaWholeBars.swift). Read from the engraved pages by the score's own geometry, never
// laid out again. Kept free of the DOM so Node can test it; the picture is the iPad page's (ipad-page/page-whole-piece.ts).
import type { PageGeometry, Rect } from "./page-reader.js";
import { type ScoreBar, ScoreGeometry } from "./score-geometry.js";
import type { ScoreTimeline } from "./score-timeline.js";

/** How the lines stand, in points: how wide a page of them is, in how many columns, the gap between two columns and `between` two lines, the room for the marks `over` a line's notes and `under` them, and more of it `above` a column's first line. */
export interface WholeSheet {
    page: number;
    columns: number;
    gap: number;
    between: number;
    over: number;
    under: number;
    above: number;
}

/** The piece shown so: its size, its bars in the piece's order, and the numbers printed over them (`LineInk.numbers`). */
export interface WholePiece {
    width: number;
    height: number;
    bars: WholeBar[];
    numbers: Rect[];
}

/** What is engraved on a line, in the page's units: the box of it all, and the numbers a mark over the notes must not cross, a bar's and an ending's. */
export interface LineInk {
    box: Rect;
    numbers: Rect[];
}

/** A bar there: its staves' box, how far its noteheads go `above` and `below` it, its system from 0, its time, and the line its time takes across it, from its start to its end. */
export interface WholeBar extends Rect {
    tick: number;
    end: number;
    system: number;
    above: number;
    below: number;
    times: { tick: number; x: number }[];
}

/** A line to draw: its page, from 1, what it takes of it at the sheet's size, and where that goes. */
export interface WholeLine {
    page: number;
    from: Rect;
    left: number;
    top: number;
}

/** The paper kept round a line's ink, in points, for the edge of a stroke. */
const EDGE = 1;

/** The lines of `pages` on `sheet`; `inkOf` a bar gives what is engraved on its line. */
export function wholePiece(pages: readonly PageGeometry[], timeline: ScoreTimeline, inkOf: (bar: ScoreBar) => LineInk, sheet: WholeSheet): WholePiece & { lines: WholeLine[] } {
    const scales = pages.map((page) => sheet.page / page.width);
    const end = [...timeline.spans, ...timeline.rests].reduce((last, span) => Math.max(last, span.end), 0);
    const geometry = new ScoreGeometry(pages, scales.map((scale) => ({ left: 0, top: 0, scale })), (id) => timeline.measureOnset(id), end);
    const found = geometry.systems.map((system) => {
        const bars = system.bars.map((index) => geometry.bars[index]);
        const scale = scales[pages.findIndex((page) => page.number === system.page)];
        const { box: ink, numbers } = inkOf(bars[0]);
        const from = { left: ink.left * scale - EDGE, top: ink.top * scale - EDGE, right: ink.right * scale + EDGE, bottom: ink.bottom * scale + EDGE };
        return {
            bars, from, page: system.page,
            numbers: numbers.map((number) => ({ left: number.left * scale, top: number.top * scale, right: number.right * scale, bottom: number.bottom * scale })),
            top: Math.min(from.top, ...bars.map((bar) => Math.min(bar.ink.top, bar.top) - sheet.over)),
            bottom: Math.max(from.bottom, ...bars.map((bar) => Math.max(bar.ink.bottom, bar.bottom) + sheet.under)),
        };
    });
    const start = Math.min(...found.map((line) => line.from.left));
    const across = Math.max(...found.map((line) => line.from.right)) - start;
    const inColumn = Math.ceil(found.length / sheet.columns);
    const piece = { width: 0, height: 0, bars: [] as WholeBar[], numbers: [] as Rect[], lines: [] as WholeLine[] };
    let below = 0;
    found.forEach((line, index) => {
        const column = Math.floor(index / inColumn);
        const top = index % inColumn === 0 ? sheet.above : below + sheet.between;
        const [right, down] = [column * (across + sheet.gap) - start, top - line.top];
        below = line.bottom + down;
        piece.width = (column + 1) * across + column * sheet.gap;
        piece.height = Math.max(piece.height, below);
        piece.lines.push({ page: line.page, from: line.from, left: line.from.left + right, top: line.from.top + down });
        piece.numbers.push(...line.numbers.map((number) => ({ left: number.left + right, top: number.top + down, right: number.right + right, bottom: number.bottom + down })));
        piece.bars.push(...line.bars.map((bar) => ({
            tick: bar.tick, end: bar.end, system: index,
            left: bar.left + right, right: bar.right + right, top: bar.top + down, bottom: bar.bottom + down,
            above: bar.ink.top + down, below: bar.ink.bottom + down,
            times: geometry.timeLine(bar, (id) => timeline.onsetOf(id)).map(({ tick, x }) => ({ tick, x: x + right })),
        })));
    });
    return piece;
}
