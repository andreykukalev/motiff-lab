// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. It keeps off printed marks and never lies on a phrase's number or name: it moves right past
// them, as a phrase's number does (phrase-signs.ts `clearOf`), while it still starts in the place's first bar, else it
// stands a row higher, over them, and is cut to its icon where there is no room for words; and its touch target never
// lies on the target of a phrase's number, so each takes its own tap. Kept free of the DOM, so Node tests the rule
// (tests/shared/label-signs.test.mjs); the iPad's page draws by it (ipad-page/page-labels.ts).
import type { Rect } from "./page-reader.js";
import { clearOf, targetOver } from "./phrase-signs.js";

/** The sign's measures, the kit's (`--polka-measure-label-sign-*`, `--polka-measure-phrase-number-right`), in pixels. */
export interface LabelSizes {
    /** The sign's left from the place's start, and its top above the staff's top line. */
    right: number;
    above: number;
    /** The top of a phrase's number above the staff's top line. */
    numberAbove: number;
    /** The icon's side, the least of the sign. */
    icon: number;
    /** The room it keeps from what it moves past. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a place starts on the page: its x, the top staff's top line, its first bar's right edge and its system's. */
export interface LabelAnchor {
    x: number;
    staffTop: number;
    bar: number;
    limit: number;
}

/** A sign placed: its ink's left and top, and its touch target. */
export interface PlacedLabel {
    left: number;
    top: number;
    /** How wide it is drawn: less than its words are where they are cut. */
    width: number;
    target: Rect;
}

/** The rows over a sign's own that it may rise to: over a phrase's number and name, and over the piece's title. */
const ROWS_ABOVE = 3;

/**
 * The sign of the labels of a place that starts at `anchor`, `words` wide and `height` high: from its place right of
 * the start, moved right past whatever is printed or written by hand where it would lie (`taken`, the boxes on its
 * system and on the one above), and until its target lies on none of the touch targets there (`targets`: the phrases'
 * numbers and letters and the signs placed before it), while it still starts in the place's first bar. With no such
 * room it rises a row at a time, never off the page; then the same with its words cut as short as a touch target; then
 * its icon stands alone right over the row of the phrases' numbers and their touch targets, in the first bar's clear room or, with none, over what is
 * printed at the start, right of the icons before it: a phrase's number and name stay readable. Words that would run past the system's end are cut there. The
 * target is a touch target high and at least as wide: centred on the ink, in a row above ending where the numbers'
 * targets begin.
 */
export function placeLabel(anchor: LabelAnchor, words: number, height: number, taken: readonly Rect[], sizes: LabelSizes,
    targets: readonly Rect[] = []): PlacedLabel {
    const top = anchor.staffTop - sizes.above;
    const home = anchor.x + sizes.right;
    const width = Math.min(words, Math.max(anchor.limit - home, sizes.target));
    const clear = (wide: number, inkTop: number, inkHeight: number, targetMiddle: number): PlacedLabel | null =>
        inRow({ left: home, top: inkTop, right: home + wide, bottom: inkTop + inkHeight }, targetMiddle, Math.min(anchor.bar, anchor.limit - wide), taken, targets, sizes);
    for (const wide of [width, Math.min(width, sizes.target)]) {
        for (let rows = 0; rows <= ROWS_ABOVE && top - rows * height >= 0; rows++) {
            const rowTop = top - rows * height;
            const placed = clear(wide, rowTop, height, rows === 0 ? top + height / 2 : rowTop + height - sizes.target / 2);
            if (placed !== null) {
                return placed;
            }
        }
    }
    const numbers = anchor.staffTop - sizes.numberAbove;
    const icon = { left: home, top: numbers - sizes.icon, right: home + sizes.icon, bottom: numbers };
    const middle = numbers - sizes.target / 2;
    const placed = clear(sizes.icon, icon.top, sizes.icon, middle)
        ?? inRow(icon, middle, anchor.limit - sizes.icon, [], targets, sizes)
        ?? { left: home, width: sizes.icon, target: targetOver(home, sizes.icon, middle, sizes.target) };
    // The icon stands in the middle of the sign's height.
    return { ...placed, top: icon.top - (height - sizes.icon) / 2 };
}

/** `ink` moved right along its row until it and its target are clear, starting no further right than `last`; else null. */
function inRow(ink: Rect, targetMiddle: number, last: number, taken: readonly Rect[], targets: readonly Rect[], sizes: LabelSizes): PlacedLabel | null {
    const width = ink.right - ink.left;
    let from = ink.left;
    // Each pass moves the sign right past a target at least, so the passes are no more than the targets.
    for (let pass = 0; pass <= targets.length; pass++) {
        const left = clearOf({ ...ink, left: from, right: from + width }, taken, sizes.gap, last + width);
        if (left === null) {
            return null;
        }
        const target = targetOver(left, width, targetMiddle, sizes.target);
        const under = targets.filter((other) => meet(target, other));
        if (under.length === 0) {
            return { left, top: ink.top, width, target };
        }
        // Its target starts where the last of those ends: the ink stands in the target's middle.
        from = Math.max(...under.map((other) => other.right)) + (target.right - target.left - width) / 2;
    }
    return null;
}

/** Two targets that share more than half a pixel: less is the rounding of boxes read back from the page. */
function meet(one: Rect, other: Rect): boolean {
    return Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.5
        && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.5;
}
