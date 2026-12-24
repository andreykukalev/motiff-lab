// Where the words of the bar before the place stand («+1 перед местом», C-04; ipad-page/page-lead-bar.ts): under the
// bar's left end, over its lower border, as C-04 draws them, and on nothing printed or written there: they move to the
// nearest clear spot under the bar, and over it where the next system leaves no room (E-leadbar-5). Kept free of the DOM,
// so Node tests the rule (tests/shared/lead-label.test.mjs).
import { meet } from "./label-signs.js";
import type { Rect } from "./page-reader.js";

/** The bar before the place on its first system, and the words' size. */
export interface LeadLabel {
    bar: Rect;
    width: number;
    height: number;
    /** The room between the words and the bar's left end, and between them and what they move past. */
    inset: number;
    clear: number;
    /** How far up and down the words may stand: to the staves of the systems over and under the bar's. */
    ceiling: number;
    floor: number;
    /** The sides of the bar's page, which they stay on. */
    page: { left: number; right: number };
}

/** A spot for some words, and how far it is from where the search began. */
export interface Spot {
    left: number;
    top: number;
    moved: number;
}

/** The left and top of the words clear of `around`; null where neither under the bar nor over it has room for them. */
export function placeLeadLabel(label: LeadLabel, around: readonly Rect[]): { left: number; top: number } | null {
    const { bar, width, height, inset, clear, page } = label;
    const home = bar.left + inset;
    // The words stay by their bar: at least half of the narrower of the two is over or under the other.
    const shared = Math.min(width, bar.right - bar.left) / 2;
    const lefts = [home, page.right - width, ...around.flatMap((mark) => [mark.right + clear, mark.left - clear - width])]
        .filter((left) => left >= page.left && left + width <= page.right && Math.min(left + width, bar.right) - Math.max(left, bar.left) >= shared);
    const row = (from: number, way: 1 | -1): Spot | undefined => lefts
        .flatMap((left) => clearSpot(label, left, from, around, way))
        .map((spot) => ({ ...spot, moved: spot.moved + Math.abs(spot.left - home) }))
        .sort((one, other) => one.moved - other.moved)[0];
    const found = row(bar.bottom - height / 2, 1) ?? row(bar.top - height / 2, -1);
    return found === undefined ? null : { left: found.left, top: found.top };
}

/** The first clear spot from `from` down (`way` 1) or up (-1) at `left`; none within the room. The marks at noteheads look for theirs by it too (head-mark-room.ts). */
export function clearSpot({ width, height, clear, ceiling, floor }: Pick<LeadLabel, "width" | "height" | "clear" | "ceiling" | "floor">, left: number, from: number, around: readonly Rect[], way: 1 | -1): Spot[] {
    let top = from;
    while (top >= ceiling && top + height <= floor) {
        const met = around.filter((mark) => meet(mark, { left, right: left + width, top, bottom: top + height }));
        if (met.length === 0) {
            return [{ left, top, moved: Math.abs(top - from) }];
        }
        top = way > 0 ? Math.max(...met.map((mark) => mark.bottom)) + clear : Math.min(...met.map((mark) => mark.top)) - clear - height;
    }
    return [];
}
