// The first system in view stays the first when the notes get another width (a panel beside them gone or back, a turn of
// the iPad, Split View; kit rules, «Открытая панель (BP-02)»): the pages change their scale with it, so the scroll alone
// would leave other bars at the top. The view's top is noted as the page scrolls, at the width the pages were laid out at:
// by the time the new size is told, the browser may have moved a page grown shorter.
import { anchorAt, lineOf, systemSpans } from "../view-anchor.js";
import { state } from "./page-state.js";
import { pagesOfView } from "./page-turning.js";

/** The view's top, in the document's pixels, and the width the pages were laid out at. */
let top = 0;
let width = 0;

/** The width the pages have; a pinch does not change it. */
function room(): number {
    return document.documentElement.clientWidth;
}

/** The pages were laid out at the width they have now. */
export function laidOut(): void {
    width = room();
}

/** The page scrolled: its view's top, unless the pages have another width than they were laid out at. */
export function noteTop(): void {
    if (room() === width) {
        top = window.scrollY;
    }
}

/**
 * Before the pages are laid out again at another width: what gives, after it, the top of the view with the same place of the
 * same system on it. The page's very top stays the top; at the same width the scroll stays as it is.
 */
export function keepTop(): () => number {
    if (room() === width) {
        return () => window.scrollY;
    }
    const spans = () => (state.geometry === null ? [] : systemSpans(state.geometry.systems, state.geometry.bars, pagesOfView()));
    const place = top > 0 ? anchorAt(spans(), top) : null;
    return () => Math.max(0, (place === null ? null : lineOf(spans(), place)) ?? 0);
}
