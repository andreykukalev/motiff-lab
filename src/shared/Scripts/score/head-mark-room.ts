// Where the marks at noteheads lie, by their sizes (issue #1256; head-marks.ts says where each has its place by its own
// note and bar). The musician's own digits lie just there, and what else is written by hand keeps clear of them. What the
// app writes gives way to all the rest: a mark that would lie on another, on a note, on another system or on a phrase's
// number or name moves to the nearest clear spot by its note, the suggested digits first, then the names; one with no
// room there is left out, and shows when the notes are larger. Kept free of the DOM, so Node tests the rules
// (tests/shared/head-mark-room.test.mjs).
import type { PlacedHeadMark } from "./head-marks.js";
import { meet } from "./label-signs.js";
import { clearSpot } from "./lead-label.js";
import type { Rect } from "./page-reader.js";

/** What is round a staff's marks, in the document's pixels. */
export interface MarkRoom {
    /** What is printed on its system, its staves with it, and on the systems over and under it, and what is written by hand. */
    around: readonly Rect[];
    /** How far up and down the marks may stand: to the staves of the systems over and under. */
    ceiling: number;
    floor: number;
    /** The sides of the page, which they stay on. */
    page: { left: number; right: number };
    /** The staff's top and bottom lines. */
    staff: { top: number; bottom: number };
}

/** A mark with its place, and its size as drawn. */
export interface MarkDrawn {
    mark: PlacedHeadMark;
    width: number;
    height: number;
    /** How far right of its left edge the middle over its note is; half its width where it is not given. */
    middle?: number;
}

/** A mark of the app's with its notehead and what is round its staff. */
export interface MarkToSettle extends MarkDrawn {
    head: Rect;
    room: MarkRoom;
}

/**
 * The box of a mark at its place by head-marks.ts, its middle at `x` (its left edge, beside the note), each row its own
 * height apart from the one before and `gap` more.
 */
export function homeBox(each: MarkDrawn, x = each.mark.x, gap = 0): Rect {
    const { mark: { y, at, row }, height } = each;
    const pitch = height + gap;
    if (at === "beside") {
        return boxAt(x, y - height / 2 + row * pitch, each);
    }
    return boxAt(x - middleOf(each), at === "below" ? y + row * pitch : y - height - row * pitch, each);
}

/** A mark with the box it was given. */
type Settled = readonly [MarkToSettle, Rect];

/**
 * For each system of the `rooms`, told by what is round it (`around`, one list for all its marks), those whose marks its
 * own may meet, itself with them: a mark is not compared with all the piece's.
 */
function roomsThatMeet(rooms: readonly MarkRoom[]): Map<MarkRoom["around"], MarkRoom["around"][]> {
    const systems = new Map(rooms.map((room) => [room.around, room]));
    return new Map([...systems].map(([around, room]) => [around,
        [...systems.values()].filter((other) => other.ceiling <= room.floor && other.floor >= room.ceiling).map((other) => other.around)]));
}

/** Where each of the app's `marks` lies, in their order, `clear` of what it moved past; null for one with no room by its note. */
export function settleHeadMarks(marks: readonly MarkToSettle[], clear: number): (Rect | null)[] {
    const settled = new Map<MarkToSettle, Rect>();
    const settledIn = new Map<MarkRoom["around"], Settled[]>(marks.map(({ room }) => [room.around, []]));
    const neighbours = roomsThatMeet(marks.map(({ room }) => room));
    const middles = spread(marks, clear);
    const names = ({ mark }: MarkToSettle): number => Number(mark.kind === "name");
    for (const each of [...marks].sort((a, b) => names(a) - names(b) || a.mark.x - b.mark.x || a.mark.row - b.mark.row)) {
        const near = (neighbours.get(each.room.around) ?? []).flatMap((system) => settledIn.get(system) ?? []);
        const home = homeBox(each, middles.get(each), clear);
        const taken = near.some(([, other]) => meet(other, home)) || each.room.around.some((other) => meet(other, home));
        const box = taken ? nearestSpot(each, home, near, clear) : home;
        if (box !== null) {
            settled.set(each, box);
            settledIn.get(each.room.around)?.push([each, box]);
        }
    }
    return marks.map((each) => settled.get(each) ?? null);
}

function middleOf({ middle, width }: MarkDrawn): number {
    return middle ?? width / 2;
}

function boxAt(left: number, top: number, { width, height }: MarkDrawn): Rect {
    return { left, top, right: left + width, bottom: top + height };
}

/** Whether a mark with its left edge at `left` is over or under its notehead, or edge to edge with it at most. */
function byItsHead(left: number, { width, head }: MarkToSettle): boolean {
    return left <= head.right && left + width >= head.left;
}

/**
 * The middles of the marks that stand on one line and would lie on each other there: side by side, `clear` of each
 * other, each moved as little as they allow together (the first of a run gives way too, so three digits at three quick
 * notes stay on one line). One that would so leave its notehead keeps its own middle.
 */
function spread(marks: readonly MarkToSettle[], clear: number): Map<MarkToSettle, number> {
    const lines = new Map<string, MarkToSettle[]>();
    for (const each of marks) {
        const line = `${each.mark.kind} ${each.mark.at} ${each.mark.y} ${each.mark.row}`;
        lines.set(line, [...(lines.get(line) ?? []), each]);
    }
    const middles = new Map<MarkToSettle, number>();
    for (const run of [...lines.values()].flatMap((line) => runsOf(line, clear))) {
        let left = run.left;
        for (const each of run.marks) {
            middles.set(each, byItsHead(left, each) ? left + middleOf(each) : each.mark.x);
            left += each.width + clear;
        }
    }
    return middles;
}

/** Marks edge to edge: `left` is where the run starts so that its marks' moves balance. */
interface MarkRun {
    marks: MarkToSettle[];
    width: number;
    left: number;
}

/** The runs of the marks of one line: a run that reaches into the one before joins it. */
function runsOf(line: readonly MarkToSettle[], clear: number): MarkRun[] {
    const runs: MarkRun[] = [];
    for (const each of [...line].sort((a, b) => a.mark.x - b.mark.x)) {
        let run: MarkRun = { marks: [each], width: each.width + clear, left: each.mark.x - middleOf(each) };
        for (let last = runs.at(-1); last !== undefined && last.left + last.width > run.left; last = runs.at(-1)) {
            runs.pop();
            const count = last.marks.length + run.marks.length;
            const left = (last.left * last.marks.length + (run.left - last.width) * run.marks.length) / count;
            run = { marks: [...last.marks, ...run.marks], width: last.width + run.width, left };
        }
        runs.push(run);
    }
    return runs;
}

/** Two digits of one column: they stand on one line over or under the notes struck together. */
function sameColumn({ mark: one }: MarkToSettle, { mark: other }: MarkToSettle): boolean {
    return one.kind === "suggested" && other.kind === "suggested" && one.at === other.at && one.x === other.x && one.y === other.y;
}

/**
 * The clear spot nearest a mark's `home` on its side of the staff, over or under its notehead or edge to edge with it at
 * most, and nearer its staff than the next system, whose it would be read as there; null with none. It may come nearer
 * the staff than its home, which is clear of the whole bar's notes. A digit of a chord stays past those of its column
 * `settled` before it, so the column keeps the order of the notes.
 */
function nearestSpot(each: MarkToSettle, home: Rect, settled: readonly Settled[], clear: number): Rect | null {
    const { mark, width, height, room } = each;
    const below = mark.at === "below";
    const around = [...settled.map(([, box]) => box), ...room.around];
    const column = settled.filter(([other]) => sameColumn(other, each)).map(([, box]) => box);
    const nearest = below ? Math.max(room.staff.bottom, ...column.map((box) => box.bottom)) + clear
        : Math.min(room.staff.top, ...column.map((box) => box.top)) - clear - height;
    const starts = [below ? Math.max(home.top, nearest) : Math.min(home.top, nearest), nearest];
    const lefts = [home.left, ...around.flatMap((box) => [box.right + clear, box.left - clear - width])]
        .filter((left) => left >= room.page.left && left + width <= room.page.right && byItsHead(left, each));
    const reach = { ceiling: (room.staff.top + room.ceiling - height) / 2, floor: (room.staff.bottom + room.floor + height) / 2 };
    const best = [...new Set(lefts)]
        .flatMap((left) => starts.flatMap((from) => clearSpot({ width, height, clear, ...reach }, left, from, around, below ? 1 : -1)))
        // A step aside counts twice: straight over or under its note a mark reads best.
        .map((spot) => ({ ...spot, moved: 2 * Math.abs(spot.left - home.left) + Math.abs(spot.top - home.top) }))
        .sort((one, other) => one.moved - other.moved)[0];
    return best === undefined ? null : boxAt(best.left, best.top, each);
}
