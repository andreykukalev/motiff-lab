// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. It never lies on a printed mark or on a phrase's number: it moves right past them, as a
// phrase's number does (phrase-signs.ts `clearOf`), within its system. Kept free of the DOM, so Node tests the rule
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
 * system), while it still ends inside the system; with no such room it stays at its place. Its target is a touch
 * target high and at least as wide, centred on the ink.
 */
export function placeLabel(anchor: LabelAnchor, width: number, height: number, taken: readonly Rect[], sizes: LabelSizes): PlacedLabel {
    const top = anchor.staffTop - sizes.above;
    const home = anchor.x + sizes.right;
    const left = clearOf({ left: home, top, right: home + width, bottom: top + height }, taken, sizes.gap, anchor.limit) ?? home;
    return { left, top, target: targetOver(left, width, top + height / 2, sizes.target) };
}
