// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02, F-25;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. Of the signs over a bar it is the nearest to the notes: a phrase's number stands over it
// (phrase-signs.ts `placeSign`), and the systems move apart for both (sign-room.ts). It keeps off printed marks and the
// labels before it: it moves right past them while it still starts in the place's first bar, else it stands over them. Kept
// free of the DOM, so Node tests the rule (tests/shared/label-signs.test.mjs); the iPad's page draws by it (ipad-page/page-labels.ts).
import type { Rect } from "./page-reader.js";
import { clearOf, marksUnder, meet, targetOver } from "./phrase-signs.js";

/** The sign's measures, the kit's (`--polka-measure-label-sign-*`, `--polka-measure-phrase-number-right`), in pixels. */
export interface LabelSizes {
    /** The sign's left from the place's start, and its top above the staff's top line. */
    right: number;
    above: number;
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
}

/** A sign placed: its ink's left and top, and its touch target. */
export interface PlacedLabel {
    left: number;
    top: number;
    /** How wide it is drawn: less than its words are where they are cut. */
    width: number;
    target: Rect;
}

/** The least of a sign with its words cut, in touch targets: a letter and «…» say no more than the icon alone. */
const WORDS_LEAST = 2;

/**
 * The sign of the labels of a place that starts at `anchor`, `words` wide and `height` high: from its place right of
 * the start, moved right past whatever is `printed` on its system where it would lie, and until its touch target lies on none
 * of the `targets` of the labels before it, while it still starts in the place's first bar; with no such room it stands over
 * what it would lie on there. Words that would run past the system's end are cut there while a word or so of them shows, else
 * the icon stands alone. The target is a touch target high and at least as wide, centred on the ink.
 */
export function placeLabel(anchor: LabelAnchor, words: number, height: number, printed: readonly Rect[], targets: readonly Rect[], sizes: LabelSizes): PlacedLabel {
    const home = anchor.x + sizes.right;
    const room = anchor.limit - home;
    const least = sizes.target * WORDS_LEAST;
    const width = words <= room ? words : room >= least ? room : sizes.icon;
    const last = Math.max(home, Math.min(anchor.bar, anchor.limit - width));
    let top = anchor.staffTop - sizes.above;
    // Each pass rises over one more thing at least, so the passes are no more than those.
    for (let pass = 0; pass < printed.length + targets.length; pass++) {
        const ink = { left: home, top, right: home + width, bottom: top + height };
        const placed = inRow(ink, last, printed, targets, sizes);
        if (placed !== null) {
            return placed;
        }
        const target = targetOver(home, width, top + height / 2, sizes.target);
        const over = Math.min(...marksUnder(ink, printed).map((mark) => mark.top - sizes.gap - height),
            ...targets.filter((other) => meet(target, other)).map((other) => other.top - (sizes.target + height) / 2));
        if (over === Infinity) {
            break;
        }
        top = over;
    }
    return { left: home, top, width, target: targetOver(home, width, top + height / 2, sizes.target) };
}

/** `ink` moved right along its row until it and its target are clear, starting no further right than `last`; else null. */
function inRow(ink: Rect, last: number, printed: readonly Rect[], targets: readonly Rect[], sizes: LabelSizes): PlacedLabel | null {
    const width = ink.right - ink.left;
    const middle = (ink.top + ink.bottom) / 2;
    let from = ink.left;
    // Each pass moves the sign right past a target at least, so the passes are no more than the targets.
    for (let pass = 0; pass <= targets.length; pass++) {
        const left = clearOf({ ...ink, left: from, right: from + width }, printed, sizes.gap, last + width);
        if (left === null) {
            return null;
        }
        const target = targetOver(left, width, middle, sizes.target);
        const under = targets.filter((other) => meet(target, other));
        if (under.length === 0) {
            return { left, top: ink.top, width, target };
        }
        // Its target starts where the last of those ends: the ink stands in the target's middle.
        from = Math.max(...under.map((other) => other.right)) + (target.right - target.left - width) / 2;
    }
    return null;
}
