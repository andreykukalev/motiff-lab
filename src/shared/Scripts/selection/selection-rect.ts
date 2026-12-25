// The rectangle a new selection is drawn with on the score (v0.6.3, #608; the approved mockup's `.trace`, the selection
// study's sections C and D; the lead's decision 2 of v0.6.3): a thin dashed box from where the stylus came down to where
// it is now, and the passage it covers. What it selects is its geometry: the systems it reaches over, time from its left
// and right sides on one system, «as text» across several (from the upper corner on the top system to the lower corner on
// the bottom one; across two pages from the earlier page's corner to the later's), snapped outward to the lines (beats, or barlines), always on every staff of the system: a bar of both staves is
// the unit, never one hand (1.7.1, Andrei 2026-11-29: «Всегда оба стана»; the hand to play is «Руки»'s).
// The iPad only (score/selection-place-layer.ts). Pure; nothing here touches the DOM.

import type { PlaceBox } from "./selection-places.js";

/** A point in the score's content pixels. */
export interface Point {
    x: number;
    y: number;
}

/** A line a passage may start or end at on one system: its tick and where it is across. */
export interface RectLine {
    tick: number;
    x: number;
}

/** A system as the rectangle reads it: its box and its lines in time order. */
export interface RectSystem extends PlaceBox {
    lines: readonly RectLine[];
}

/** A passage the rectangle covers, on both hands. */
export interface RectPassage {
    start: number;
    end: number;
}

/** The rectangle from the press to the pointer, whichever way it was drawn. */
export function traceBox(from: Point, to: Point): PlaceBox {
    return { left: Math.min(from.x, to.x), right: Math.max(from.x, to.x), top: Math.min(from.y, to.y), bottom: Math.max(from.y, to.y) };
}

/** The systems (in time order) a box reaches over, each system widened by `reach` all round, as a press on the music is. */
export function coveredSystems<T extends PlaceBox>(box: PlaceBox, systems: readonly T[], reach: number): T[] {
    return systems.filter((system) => system.top - reach <= box.bottom && system.bottom + reach >= box.top
        && system.left - reach <= box.right && system.right + reach >= box.left);
}

/** The last line at or left of `x`; the system's first line left of it all. */
function lineAtOrBefore(lines: readonly RectLine[], x: number): number | undefined {
    let found = lines[0]?.tick;
    for (const line of lines) {
        if (line.x <= x) {
            found = line.tick;
        }
    }
    return found;
}

/** The first line at or right of `x` after `start`; the system's last line right of it all. */
function lineAtOrAfter(lines: readonly RectLine[], x: number, start: number): number | undefined {
    const later = lines.filter((line) => line.tick > start);
    return (later.find((line) => line.x >= x) ?? later[later.length - 1])?.tick;
}

/** Whether two systems stand on pages side by side: neither is over the other. */
function beside(one: PlaceBox, other: PlaceBox): boolean {
    return one.right <= other.left || other.right <= one.left;
}

/** The system nearest a point. */
function nearest(systems: readonly RectSystem[], point: Point): RectSystem {
    const away = (system: RectSystem): number => Math.hypot(Math.max(system.left - point.x, 0, point.x - system.right), Math.max(system.top - point.y, 0, point.y - system.bottom));
    return systems.reduce((best, system) => (away(system) < away(best) ? system : best));
}

/** Where a passage read «as text» starts and ends: a corner of the rectangle and the system it is read on. */
interface PassageEnds {
    first: RectSystem;
    last: RectSystem;
    from: Point;
    to: Point;
}

/**
 * The ends of the passage between two corners: over two pages side by side the one earlier in
 * time first (scrolled, the pages stand two to a row: the next may be to the left, a row down), on one page the upper. */
function passageEnds(from: Point, to: Point, covered: readonly RectSystem[]): PassageEnds {
    const pressed = nearest(covered, from);
    const reached = nearest(covered, to);
    if (beside(pressed, reached)) {
        return covered.indexOf(pressed) < covered.indexOf(reached) ? { first: pressed, last: reached, from, to } : { first: reached, last: pressed, from: to, to: from };
    }
    const page = covered.filter((system) => !beside(system, pressed));
    const [upper, lower] = from.y <= to.y ? [from, to] : [to, from];
    return { first: page[0], last: page[page.length - 1], from: upper, to: lower };
}

/**
 * The passage a rectangle drawn from `from` to `to` covers (section D, Создание, by the rectangle's geometry): null while it
 * reaches over no system. On one system from the line at or before its left side to the line at or after its right side,
 * never shorter than one step; over several, «as text», from the upper corner's x on the top system to the lower corner's
 * x on the bottom one; over two pages side by side from the corner on the earlier page to the one on the later, never the
 * other systems the rectangle lies over (E-edge-8). Both hands either way.
 */
export function rectPassage(from: Point, to: Point, systems: readonly RectSystem[], reach: number): RectPassage | null {
    const box = traceBox(from, to);
    const covered = coveredSystems(box, systems, reach);
    if (covered.length === 0) {
        return null;
    }
    const ends = passageEnds(from, to, covered);
    const one = ends.first === ends.last;
    const start = lineAtOrBefore(ends.first.lines, one ? box.left : ends.from.x);
    const end = start === undefined ? undefined : lineAtOrAfter(ends.last.lines, one ? box.right : ends.to.x, start);
    if (start === undefined || end === undefined) {
        return null;
    }
    return { start, end };
}
