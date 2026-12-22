// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. It never lies on a printed mark or on a phrase's number: it moves right past them, as a
// phrase's number does (phrase-signs.ts `clearOf`), within its system; and its touch target never lies on the target
// of a phrase's number or of another sign, so each takes its own tap. Kept free of the DOM, so Node tests the rule
// (tests/shared/label-signs.test.mjs); the iPad's page draws by it (ipad-page/page-labels.ts).
import type { Rect } from "./page-reader.js";
import { clearOf, targetOver } from "./phrase-signs.js";

/** The sign's measures, the kit's (`--polka-measure-label-sign-*`, `--polka-measure-phrase-number-right`), in pixels. */
export interface LabelSizes {
    /** The sign's left from the place's start, and its top above the staff's top line. */
    right: number;
    above: number;
    /** The room it keeps from what it moves past. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a place starts on the page: its x, the top staff's top line, and how far right its system goes. */
export interface LabelAnchor {
    x: number;
    staffTop: number;
    limit: number;
}

/** A sign placed: its ink's left and top, and its touch target. */
export interface PlacedLabel {
    left: number;
    top: number;
    target: Rect;
}

/**
 * The sign of the labels of a place that starts at `anchor`, `width` wide and `height` high: from its place right of
 * the start, moved right past whatever is printed or written by hand where it would lie (`taken`, the boxes on its
 * system), and until its target lies on none of the touch targets there (`targets`: the phrases' numbers and letters
 * and the signs placed before it), while it still ends inside the system; with no such room it stays at its place.
 * Its target is a touch target high and at least as wide, centred on the ink.
 */
export function placeLabel(anchor: LabelAnchor, width: number, height: number, taken: readonly Rect[], sizes: LabelSizes,
    targets: readonly Rect[] = []): PlacedLabel {
    const top = anchor.staffTop - sizes.above;
    const home = anchor.x + sizes.right;
    const middle = top + height / 2;
    let from = home;
    // Each pass moves the sign right past a target at least, so the passes are no more than the targets.
    for (let pass = 0; pass <= targets.length; pass++) {
        const left = clearOf({ left: from, top, right: from + width, bottom: top + height }, taken, sizes.gap, anchor.limit);
        if (left === null) {
            break;
        }
        const target = targetOver(left, width, middle, sizes.target);
        const under = targets.filter((other) => other.right > target.left && other.left < target.right && other.bottom > target.top && other.top < target.bottom);
        if (under.length === 0) {
            return { left, top, target };
        }
        // Its target starts where the last of those ends: the ink stands in the target's middle.
        from = Math.max(...under.map((other) => other.right)) + (target.right - target.left - width) / 2;
    }
    return { left: home, top, target: targetOver(home, width, middle, sizes.target) };
}
