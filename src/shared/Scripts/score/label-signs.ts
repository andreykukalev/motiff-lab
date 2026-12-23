// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. It keeps off printed marks and never lies on a phrase's number or name: it moves right past
// them, as a phrase's number does (phrase-signs.ts `clearOf`), while it still starts in the place's first bar, else it
// stands a row higher, over them, and is its icon alone where there is no room for words. It never rises into the system
// above, whose notes are another place's: between close systems the icon stands in the numbers' row, after the number
// and its name. Its touch target keeps off those of the phrases' numbers, so each takes its own tap. Kept free of the DOM, so Node tests the rule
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
    /** How high a phrase's number is. */
    number: number;
    /** The icon's side, the least of the sign. */
    icon: number;
    /** The room it keeps from what it moves past. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a place stands on the page: its start's x, its top staff's top line, its first bar's right edge and its system's. */
export interface LabelAnchor {
    x: number;
    staffTop: number;
    bar: number;
    limit: number;
    /** How far right the icon alone may reach for the place: to where what follows it starts, or into the page's margin. */
    end: number;
    /** The foot of the staves of the system above, 0 with none: no sign rises over it, into another line's notes. */
    ceiling: number;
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

/** The least of a sign with its words cut, in touch targets: a letter and «…» say no more than the icon alone. */
const WORDS_LEAST = 2;

/**
 * The sign of the labels of a place that starts at `anchor`, `words` wide and `height` high: from its place right of
 * the start, moved right past whatever is printed or written by hand where it would lie (`taken`, the boxes on its
 * system and on the one above), and until its target lies on none of the touch targets there (`targets`: the phrases'
 * numbers and letters and the signs placed before it), while it still starts in the place's first bar. With no such
 * room it rises a row at a time, never into the system above nor off the page. Words that would run past the system's
 * end are cut there, while a word or so of them shows. With no room for words the icon stands alone: over the row of the
 * phrases' numbers and their touch targets in the first bar; else, where the systems stand too close for that, in the
 * numbers' own row, right of the phrase's number and name as far as the place goes, its target sharing the room with
 * theirs where there is no whole one; and with no clear room there either, over its own system's print as a number is,
 * past what is `written` by hand alone. A phrase's number and name stay readable, and no sign lies on another system.
 * The target is a touch target high and at least as wide: centred on the ink, in a row above ending where the numbers'
 * targets begin.
 */
export function placeLabel(anchor: LabelAnchor, words: number, height: number, taken: readonly Rect[], sizes: LabelSizes,
    targets: readonly Rect[] = [], written: readonly Rect[] = taken): PlacedLabel {
    const top = anchor.staffTop - sizes.above;
    const home = anchor.x + sizes.right;
    const row = (width: number, inkTop: number, inkHeight: number, targetMiddle: number, last: number): PlacedLabel | null =>
        inkTop < anchor.ceiling ? null
            : inRow({ left: home, top: inkTop, right: home + width, bottom: inkTop + inkHeight }, targetMiddle, last, taken, targets, sizes);
    const width = Math.min(words, Math.max(anchor.limit - home, sizes.target * WORDS_LEAST));
    for (let rows = 0; rows <= ROWS_ABOVE; rows++) {
        const rowTop = top - rows * height;
        const placed = row(width, rowTop, height, rows === 0 ? top + height / 2 : rowTop + height - sizes.target / 2, Math.min(anchor.bar, anchor.limit - width));
        if (placed !== null) {
            return placed;
        }
    }
    const over = anchor.staffTop - sizes.numberAbove - sizes.icon;
    const beside = anchor.staffTop - sizes.numberAbove + sizes.number / 2;
    const ink = { left: home, top: beside - sizes.icon / 2, right: home + sizes.icon, bottom: beside + sizes.icon / 2 };
    const icon = row(sizes.icon, over, sizes.icon, over + sizes.icon - sizes.target / 2, Math.min(anchor.bar, anchor.limit - sizes.icon))
        ?? row(sizes.icon, ink.top, sizes.icon, beside, anchor.end - sizes.icon)
        ?? squeezed(ink, clearOf(ink, taken, sizes.gap, anchor.end) ?? clearOf(ink, written, sizes.gap / 2, Infinity) ?? home, targets, sizes);
    // The icon stands in the middle of the sign's height.
    return { ...icon, top: icon.top - (height - sizes.icon) / 2 };
}

/** Whether the icon alone has room over the row of the phrases' numbers, under the system above. */
export function overNumbers({ staffTop, ceiling }: Pick<LabelAnchor, "staffTop" | "ceiling">, sizes: Pick<LabelSizes, "numberAbove" | "icon">): boolean {
    return staffTop - sizes.numberAbove - sizes.icon >= ceiling;
}

/**
 * The icon at `left` in the numbers' row, where it has no room for a whole target: its target is what the `targets`
 * beside it leave, as two close signs' targets share theirs (phrase-signs.ts `splitTargets`), never less than its ink.
 */
function squeezed(ink: Rect, left: number, targets: readonly Rect[], sizes: LabelSizes): PlacedLabel {
    const target = targetOver(left, sizes.icon, (ink.top + ink.bottom) / 2, sizes.target);
    for (const other of targets.filter((each) => meet(target, each))) {
        if (other.left < left) {
            target.left = Math.min(left, Math.max(target.left, other.right));
        } else {
            target.right = Math.max(left + sizes.icon, Math.min(target.right, other.left));
        }
    }
    return { left, top: ink.top, width: sizes.icon, target };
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
