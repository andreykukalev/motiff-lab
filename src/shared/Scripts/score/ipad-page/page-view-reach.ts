// How far down a view of the iPad's row of pages (page-turning.ts) reaches: whether it is taller than the room, so that it
// scrolls within itself, and where it ends. It only measures; the view shown and its scroll are page-turning.ts's.
import { footHeld, heldReach, ownReach } from "./page-foot.js";
import { roomInView } from "./page-layout.js";

/** The height of the highest of `pages`, in the document's pixels. */
function highest(pages: readonly HTMLElement[]): number {
    return Math.max(...pages.map((page) => page.getBoundingClientRect().height));
}

/**
 * Whether `view`, the pages of one view, is taller than the room: only then does it scroll within itself. A view whole in
 * the room rests at its top whatever place is asked for on it, though the document may reach below the room (the margins
 * round the page, or an overlay laid lower, as WebKit showed): else it would show below its pages. With room under it for
 * the open strip (page-foot.ts) it scrolls too.
 */
export function viewTaller(view: readonly HTMLElement[]): boolean {
    return footHeld() || highest(view) > roomInView() + 1;
}

/**
 * How far down `view` of the row `all` reaches, in the document's pixels, with the room held under it. The row is as high
 * as its longest page, and one with a place not read (page-unread.ts) is longer than the others: a view of shorter pages
 * ends sooner by the difference, one whole in the room at the room's foot, so a turn has nothing to scroll through first
 * (E-score-15).
 */
export function reachOf(view: readonly HTMLElement[], all: readonly HTMLElement[]): number {
    if (!viewTaller(view)) {
        return window.innerHeight;
    }
    return Math.max(ownReach() - highest(all) + highest(view), heldReach(), window.innerHeight);
}
