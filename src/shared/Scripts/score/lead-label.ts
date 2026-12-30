// Where the words of the bar before the place stand («+1 перед местом», C-04; ipad-page/page-lead-bar.ts): under the
// bar's left end, over its lower border, as C-04 draws them, and on nothing printed or written there: they move to the
// nearest clear spot under the bar, and over it where the next system leaves no room (E-leadbar-5). Kept free of the DOM,
// so Node tests the rule (tests/shared/lead-label.test.mjs). A chord's name over its bar («Аккорды по кругу»,
// ipad-page/page-chords.ts) looks for its spot by the same rule (`spotByBar`).
import { meet } from "./phrase-signs.js";
import type { Rect } from "./page-reader.js";

/** Some words that stand by a bar: the bar, their size, and the room they have. */
export interface BarWords {
    bar: Pick<Rect, "left" | "right">;
    width: number;
    height: number;
    /** The room between the words and what they move past. */
    clear: number;
    /** How far up and down the words may stand: to the staves of the systems over and under the bar's. */
    ceiling: number;
    floor: number;
    /** The sides of the bar's page, which they stay on. */
    page: { left: number; right: number };
}

/** The bar before the place on its first system, and its words. */
export interface LeadLabel extends BarWords {
    bar: Rect;
    /** The room between the words and the bar's left end. */
    inset: number;
}

/** A spot for some words, and how far it is from where the search began. */
export interface Spot {
    left: number;
    top: number;
    moved: number;
}

/** The left and top of the words clear of `around`; null where neither under the bar nor over it has room for them. */
export function placeLeadLabel(label: LeadLabel, around: readonly Rect[]): { left: number; top: number } | null {
    const { bar, height, inset } = label;
    const home = bar.left + inset;
    const found = spotByBar(label, { left: home, top: bar.bottom - height / 2 }, around, 1) ?? spotByBar(label, { left: home, top: bar.top - height / 2 }, around, -1);
    return found === undefined ? null : { left: found.left, top: found.top };
}

/** The clear spot nearest `home`, beside it or from its height down (`way` 1) or up (-1), where the words stay by their bar and on its page; none within the room. */
export function spotByBar(words: BarWords, home: { left: number; top: number }, around: readonly Rect[], way: 1 | -1): Spot | undefined {
    const { bar, width, clear, page } = words;
    // By their bar: at least half of the narrower of the two is over or under the other.
    const shared = Math.min(width, bar.right - bar.left) / 2;
    return [home.left, page.right - width, ...around.flatMap((mark) => [mark.right + clear, mark.left - clear - width])]
        .filter((left) => left >= page.left && left + width <= page.right && Math.min(left + width, bar.right) - Math.max(left, bar.left) >= shared)
        .flatMap((left) => clearSpot(words, left, home.top, around, way))
        .map((spot) => ({ ...spot, moved: spot.moved + Math.abs(spot.left - home.left) }))
        .sort((one, other) => one.moved - other.moved)[0];
}

/** The first clear spot from `from` down (`way` 1) or up (-1) at `left`; none within the room. The marks at noteheads look for theirs by it too (head-mark-room.ts). */
export function clearSpot({ width, height, clear, ceiling, floor }: Pick<BarWords, "width" | "height" | "clear" | "ceiling" | "floor">, left: number, from: number, around: readonly Rect[], way: 1 | -1): Spot[] {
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
