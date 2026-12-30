// How the notes go from the lines they stood on to the lines they stand on now (behavior.md, part 10, «Что куда движется»;
// ipad-page/page-lines-motion.ts moves them so): which pieces of the old picture go where, by the place of every bar on the
// screen before and after. The line with the bar worked on goes to the line that holds that bar now; of the other lines only
// one that begins with the same bar is still the same line. A bar both have goes straight and changes its width; every other
// bar fades where it was and comes where it is. No DOM: all in the pixels of the view.
import type { Rect } from "./page-reader.js";

export interface Span {
    top: number;
    bottom: number;
}

/**
 * A stretch across a line that moves as one: a bar, by the tick it starts at; `signs`, what is before the first bar's notes
 * (the brace, the bar's number, the clefs, the key and the meter); `end`, the margin after the last bar.
 */
export interface Cell {
    key: number | "signs" | "end";
    left: number;
    right: number;
}

/** A line as it stands on the screen, or the title over the first one. */
export interface SeenLine extends Span {
    /** Its first bar's tick, or the title's name: by it a line is the same one on other lines. */
    starts: number | string;
    /** From its highest staff's top to its lowest one's foot: by them the line changes its height. */
    staves: Span;
    /** Its cells from left to right, each beginning where the one before ends. */
    cells: readonly Cell[];
}

/** A piece of a line both pictures have: where it stood and where it stands now. */
export interface Slice {
    was: Rect;
    now: Rect;
    /** What it holds. */
    keys: readonly Cell["key"][];
    /** Which line it was on and which it is on now, by their places in the lists given. */
    lines: { was: number; now: number };
    /** On the line with the bar worked on, which lies over every other. */
    kept: boolean;
    /** How a height on the old line becomes one on the new: by the staves. */
    down: Change;
}

/** A number `x` becomes `x * by + add`. */
interface Change {
    by: number;
    add: number;
}

/** Cells whose edges come so near to where one stretch would bring them move as one, in pixels. */
const ALIKE_PX = 0.5;
/** A way is looked at in so many steps for whether it crosses another. */
const STEPS = 20;

function change(was: { from: number; to: number }, now: { from: number; to: number }): Change {
    const by = was.to > was.from ? (now.to - now.from) / (was.to - was.from) : 1;
    return { by, add: now.from - was.from * by };
}

function back({ by, add }: Change): Change {
    return { by: 1 / by, add: -add / by };
}

const changed = (x: number, { by, add }: Change): number => x * by + add;

function moved(box: Rect, across: Change, down: Change): Rect {
    return { left: changed(box.left, across), right: changed(box.right, across), top: changed(box.top, down), bottom: changed(box.bottom, down) };
}

const acrossOf = ({ was, now }: Pick<Slice, "was" | "now">): Change => change({ from: was.left, to: was.right }, { from: now.left, to: now.right });

/** Where the old picture's piece comes: over the new one, its staves on the new staves. */
export function comesTo(slice: Slice): Rect {
    return moved(slice.was, acrossOf(slice), slice.down);
}

/** Where the new picture's piece comes from: over the old one. */
export function comesFrom(slice: Slice): Rect {
    return moved(slice.now, back(acrossOf(slice)), back(slice.down));
}

/** Where `box` comes as what is at `from` goes to `to`, stretched. */
export function carried(box: Rect, from: Rect, to: Rect): Rect {
    return moved(box, acrossOf({ was: from, now: to }), change({ from: from.top, to: from.bottom }, { from: to.top, to: to.bottom }));
}

/** Where `box` of the new picture, on the piece `slice` holds, is seen when that went `share` of its way. */
export function onTheWay(box: Rect, slice: Slice, share: number): Rect {
    return between(moved(box, back(acrossOf(slice)), back(slice.down)), box, share);
}

function between(from: Rect, to: Rect, share: number): Rect {
    const at = (one: number, other: number): number => one + (other - one) * share;
    return { left: at(from.left, to.left), right: at(from.right, to.right), top: at(from.top, to.top), bottom: at(from.bottom, to.bottom) };
}

const barsOf = (line: SeenLine): number[] => line.cells.flatMap(({ key }) => (typeof key === "number" ? [key] : []));

/**
 * The pieces of the old lines that are on the new ones too, those of the line with the bar at `anchor` last, in `view`'s sight
 * before or after. A line whose way crosses another's does not go: it would lie on its notes, so it fades and comes.
 */
export function slicesOf(was: readonly SeenLine[], now: readonly SeenLine[], anchor: number | null, view: Rect): Slice[] {
    const holds = (line: SeenLine): boolean => anchor !== null && barsOf(line).includes(anchor);
    const seen = (box: Rect): boolean => box.right > view.left && box.left < view.right && box.bottom > view.top && box.top < view.bottom;
    const lines = was.map((line, index) => {
        const kept = holds(line);
        const next = now.findIndex((other) => (kept ? holds(other) : !holds(other) && other.starts === line.starts));
        return next < 0 ? [] : slicesOn(line, now[next], { was: index, now: next }, kept).filter((slice) => seen(slice.was) || seen(slice.now));
    }).sort((one, other) => Number(other[0]?.kept ?? false) - Number(one[0]?.kept ?? false));
    const goes: Slice[][] = [];
    for (const line of lines) {
        if (!goes.flat().some((other) => line.some((slice) => cross(slice, other)))) {
            goes.push(line);
        }
    }
    return goes.reverse().flat();
}

/** Whether two pieces lie on each other anywhere on their way. */
function cross(one: Slice, other: Slice): boolean {
    return Array.from({ length: STEPS + 1 }, (_, step) => step / STEPS).some((share) => {
        const [a, b] = [between(one.was, one.now, share), between(other.was, other.now, share)];
        return Math.min(a.right, b.right) - Math.max(a.left, b.left) > 1 && Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 1;
    });
}

/** The pieces two pictures of one line have: neighbours that go by one stretch are one piece. */
function slicesOn(was: SeenLine, now: SeenLine, lines: Slice["lines"], kept: boolean): Slice[] {
    const down = change({ from: was.staves.top, to: was.staves.bottom }, { from: now.staves.top, to: now.staves.bottom });
    const slices: Slice[] = [];
    let before = { was: -1, now: -1 };
    was.cells.forEach((cell, index) => {
        const next = now.cells.findIndex((other) => other.key === cell.key);
        const to = now.cells[next];
        if (to === undefined || !sameSides(cell.key, was, now) || cell.right <= cell.left || to.right <= to.left) {
            return;
        }
        const last = slices.at(-1);
        const slice: Slice = {
            was: { left: cell.left, right: cell.right, top: was.top, bottom: was.bottom },
            now: { left: to.left, right: to.right, top: now.top, bottom: now.bottom }, keys: [cell.key], lines, kept, down,
        };
        if (last !== undefined && before.was === index - 1 && before.now === next - 1 && asOne(last, slice)) {
            slices[slices.length - 1] = { ...last, was: { ...last.was, right: cell.right }, now: { ...last.now, right: to.right }, keys: [...last.keys, cell.key] };
        } else {
            slices.push(slice);
        }
        before = { was: index, now: next };
    });
    return slices;
}

/** The signs before the first bar are of the line that begins with it, the margin of the one that ends with the last. */
function sameSides(key: Cell["key"], was: SeenLine, now: SeenLine): boolean {
    return key === "signs" ? was.starts === now.starts : key !== "end" || barsOf(was).at(-1) === barsOf(now).at(-1);
}

/** Whether `next`, right after `slice`, comes where `slice`'s stretch brings it, and `slice` where that of both does. */
function asOne(slice: Slice, next: Slice): boolean {
    const both = change({ from: slice.was.left, to: next.was.right }, { from: slice.now.left, to: next.now.right });
    return Math.abs(changed(next.was.left, both) - next.now.left) < ALIKE_PX;
}

/** Whether no bar went to another line: `was` and `now`, the ticks the lines of the whole piece begin at. */
export function sameLines(was: readonly number[], now: readonly number[]): boolean {
    return was.length === now.length && was.every((tick, index) => tick === now[index]);
}

/** Whether every piece stands where it stood. */
export function standStill(slices: readonly Slice[]): boolean {
    return slices.every(({ was, now }) => (["left", "right", "top", "bottom"] as const).every((side) => Math.abs(was[side] - now[side]) < ALIKE_PX));
}

/**
 * From where to where each line of a page reaches, from the top down: its own box and the `marks` nearest to it (their
 * labels, numbers, flags), and never over the middle between it and the next one, so that no two of them have the same paper.
 * A box is higher than what is seen of it (the engraver's words have air over them): the notes' own `ink` is never cut for it.
 */
export function reachOfLines(boxes: readonly (Span & { ink: Span })[], marks: readonly Span[]): Span[] {
    const between = boxes.map((box, index) => {
        if (index === 0) {
            return -Infinity;
        }
        const before = boxes[index - 1];
        const [foot, top] = [before.ink.bottom, box.ink.top];
        return foot > top ? (foot + top) / 2 : Math.min(top, Math.max(foot, (before.bottom + box.top) / 2));
    });
    return boxes.map((box, index) => {
        const [from, to] = [between[index], between[index + 1] ?? Infinity];
        const own = [box, ...marks.filter(({ top, bottom }) => (top + bottom) / 2 >= from && (top + bottom) / 2 < to)];
        return { top: Math.max(from, Math.min(...own.map(({ top }) => top))), bottom: Math.min(to, Math.max(...own.map(({ bottom }) => bottom))) };
    });
}
