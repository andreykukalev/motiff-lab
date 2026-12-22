// Where the signs of the musician's own phrases stand over the notes (kit «Полка», «Знак своей фразы» and «Части фразы»,
// canvas F-01…F-13; brief 4.3.9, 4.3.19): the phrase's number by hand right of its first barline with its name beside
// it, a breath comma left of the barline it ends at, a short stroke at a part's boundary, and the parts' letters only on
// the chosen phrase (the first right after the number). Only pencil signs: no plate, frame or arc. A number never lies on
// a printed mark: it moves right past it inside its bar. And the rule of the pencil's boundary tool (canvas B-17; brief
// 4.3.11): a tap sets a boundary at the nearest barline or note of the bar tapped, or takes away the one that stands
// there; a boundary dragged goes to another one; the piece's last barline is the stop that closes the last phrase. Kept free of the DOM, so Node tests the rules
// (tests/shared/phrase-signs.test.mjs); the iPad's page draws by them (ipad-page/page-phrases.ts).
import type { Rect } from "./page-reader.js";
import { barsSpan } from "./bar-numerals.js";
import { tickInBar } from "./score-geometry.js";

/** The signs' measures, the kit's (`--polka-measure-phrase-*`), in pixels. */
export interface SignSizes {
    /** The number's left from the barline, and its top above the staff's top line. */
    numberRight: number;
    numberAbove: number;
    /** The comma's left before the barline, and its top above the top line. */
    commaLeft: number;
    commaAbove: number;
    /** A part's stroke: its left before the barline, and its top above the top line. */
    partLeft: number;
    partAbove: number;
    /** The room between a number, its first part's letter and its name. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a boundary is on the page: its system, its x (the barline, or the note it stands at), the top staff's top line. */
export interface SignAnchor {
    system: number;
    x: number;
    staffTop: number;
    /** How far right a sign may move here: its bar's right edge. */
    limit: number;
}

/** A sign's words as drawn: how wide each is, and how high its tallest is. */
export interface SignInk {
    number: number;
    /** The first part's letter, 0 while the phrase is not the chosen one or is not divided. */
    letter: number;
    /** The name, 0 for none. */
    name: number;
    height: number;
}

/** A phrase's sign at its start, placed: the left of each word it has, and their common top. */
export interface PlacedSign {
    top: number;
    number: number;
    letter: number | null;
    name: number | null;
    right: number;
}

/**
 * The number of a phrase that starts at `anchor`, with its first part's letter and its name after it: from the kit's
 * place right of the barline, moved right past whatever is printed where it would lie (`printed`, the boxes on its
 * system), as long as it still ends inside its bar; where there is no such room it stays at the kit's place.
 */
export function placeSign(anchor: SignAnchor, ink: SignInk, printed: readonly Rect[], sizes: SignSizes): PlacedSign {
    const width = ink.number + (ink.letter > 0 ? sizes.gap + ink.letter : 0) + (ink.name > 0 ? sizes.gap + ink.name : 0);
    const top = anchor.staffTop - sizes.numberAbove;
    const home = anchor.x + sizes.numberRight;
    const left = clearOf({ left: home, top, right: home + width, bottom: top + ink.height }, printed, sizes.gap, anchor.limit) ?? home;
    const letter = ink.letter > 0 ? left + ink.number + sizes.gap : null;
    const afterLetter = letter === null ? left + ink.number : letter + ink.letter;
    return { top, number: left, letter, name: ink.name > 0 ? afterLetter + sizes.gap : null, right: left + width };
}

/**
 * The left a box takes when it moves right until nothing printed lies under it, `gap` clear of each thing it passes;
 * null when it would then end past `limit`.
 */
export function clearOf(box: Rect, printed: readonly Rect[], gap: number, limit: number): number | null {
    const width = box.right - box.left;
    let left = box.left;
    // Each pass moves past at least one box, so the passes are no more than the boxes.
    for (let pass = 0; pass <= printed.length; pass++) {
        const under = printed.filter((mark) => mark.right > left && mark.left < left + width && mark.bottom > box.top && mark.top < box.bottom);
        if (under.length === 0) {
            return left + width <= limit ? left : null;
        }
        left = Math.max(...under.map((mark) => mark.right)) + gap;
    }
    return null;
}

/** A touch target `side` wide at least and `side` high, centred on a word `width` wide at `left` whose middle is at `middle`. */
export function targetOver(left: number, width: number, middle: number, side: number): Rect {
    const wide = Math.max(width, side);
    const centre = left + width / 2;
    return { left: centre - wide / 2, right: centre + wide / 2, top: middle - side / 2, bottom: middle + side / 2 };
}

/**
 * Close targets share the room between them: two on one system that overlap meet halfway between the words they stand
 * on, so each is still pressed where it is drawn (a number and the letter right after it). `targets` in any order;
 * changed in place.
 */
export function splitTargets(targets: readonly { rect: Rect; system: number }[]): void {
    const ordered = [...targets].sort((a, b) => a.system - b.system || centre(a.rect) - centre(b.rect));
    ordered.forEach((target, index) => {
        const next = ordered[index + 1];
        if (next === undefined || next.system !== target.system || target.rect.right <= next.rect.left
            || target.rect.bottom <= next.rect.top || next.rect.bottom <= target.rect.top) {
            return;
        }
        const half = (centre(target.rect) + centre(next.rect)) / 2;
        target.rect.right = half;
        next.rect.left = half;
    });
}

function centre(rect: Rect): number {
    return (rect.left + rect.right) / 2;
}

// MARK: the pencil's boundary tool

/**
 * Where a boundary may stand in a bar: its two barlines and the starts of its notes between them (`onsets`), in time
 * order, each once.
 */
export function boundaryStops(bar: { tick: number; end: number }, onsets: readonly number[]): number[] {
    const inside = onsets.filter((onset) => onset > bar.tick && onset < bar.end);
    return [...new Set([bar.tick, ...inside, bar.end])].sort((a, b) => a - b);
}

/** Of the `stops`, the nearest to `tick`, the earlier of two as near; undefined with none. */
export function nearestStop(stops: readonly number[], tick: number): number | undefined {
    let best: number | undefined;
    for (const stop of stops) {
        if (best === undefined || Math.abs(stop - tick) < Math.abs(best - tick)) {
            best = stop;
        }
    }
    return best;
}

/**
 * The stop nearest `x` across a bar whose time runs through `points` (its onsets with their x, as the playhead crosses
 * it). In the piece's last bar, which ends at the piece's end, a tap past the last note so lands at its right barline:
 * the boundary there closes the last phrase (brief 4.3.11; Andrei's answer of 22.12).
 */
export function stopIn(bar: Rect & { tick: number; end: number }, points: readonly { tick: number; x: number }[], x: number): number | undefined {
    return nearestStop(boundaryStops(bar, points.map((point) => point.tick)), tickInBar(bar, points, x));
}

/** What a tap of the boundary tool asks for: a boundary set at a tick, or the one that stands there taken away. */
export type BoundaryTap = { set: number } | { remove: number };

/**
 * A tap of the boundary tool at the stop `at` (canvas B-17): the boundary that stands there (`boundaries`: the phrases'
 * and the parts') is taken away, else one is set there. Null at the piece's start, where the first phrase starts and
 * no boundary can stand.
 */
export function boundaryTap(boundaries: readonly number[], at: number): BoundaryTap | null {
    if (at <= 0) {
        return null;
    }
    return boundaries.includes(at) ? { remove: at } : { set: at };
}

/**
 * Where a boundary dragged from `from` may be let go: strictly between its neighbours among the boundaries of its own
 * kind (`around`, in time order, with the piece's start and end at its ends), as music-core moves it; null at `from`
 * itself and outside them.
 */
export function boundaryDrop(around: readonly number[], from: number, to: number | undefined): number | null {
    const index = around.indexOf(from);
    if (to === undefined || index <= 0 || index >= around.length - 1 || to === from) {
        return null;
    }
    return to > around[index - 1] && to < around[index + 1] ? to : null;
}

/** A bar's start with the number printed on it, for the words of a dragged boundary. */
export interface NumberedBar {
    at: number;
    bar: number;
}

/**
 * The two phrases a boundary at `to` would make between `before` and `after`, as B-17 writes them: «1–4 · 5–8», each
 * by the printed numbers of the bars it touches (`bars` in time order) as the screen writes bars (`barsSpan`: one bar
 * «4.», from a pickup that starts on beat `pickupBeat` «0.3–4»); "" while the bars are not known.
 */
export function boundaryCaption(bars: readonly NumberedBar[], before: number, to: number, after: number, pickupBeat: number | null = null): string {
    const span = (start: number, end: number): string | null => {
        const first = barOf(bars, start);
        const last = barOf(bars, end - 1);
        return first === null || last === null ? null : barsSpan(first, last, pickupBeat);
    };
    const parts = [before < to ? span(before, to) : null, to < after ? span(to, after) : null].filter((part) => part !== null);
    return parts.join(" · ");
}

/** The printed number of the bar that holds `tick`: the last that starts at or before it; null before the first. */
function barOf(bars: readonly NumberedBar[], tick: number): number | null {
    let found: number | null = null;
    for (const bar of bars) {
        if (bar.at > tick) {
            break;
        }
        found = bar.bar;
    }
    return found;
}
