// The first system in view stays the first when the notes get another room (a panel beside or under them gone or back, Split
// View, a turn of the iPad; kit rules, «Открытая панель (BP-02)»): the pages change their scale with it, and a taller room
// cannot scroll as far, so the scroll alone would leave other bars at the top. The view's top is noted as the page
// scrolls, in the room the pages were laid out in: by the time the new size is told, the browser may have moved a page
// grown shorter.
import { anchorAt, lineOf, systemSpans } from "../view-anchor.js";
import { state } from "./page-state.js";
import { holdView } from "./page-foot.js";
import { keepView, pagesOfView } from "./page-turning.js";

interface Room {
    width: number;
    height: number;
}

/** The view's top, in the document's pixels, and the room the pages were laid out in. */
let top = 0;
let laid: Room = { width: 0, height: 0 };
/** The new room of the notes comes with the closing of «Крупно»; one this much later, in ms, is another matter (a panel, a turn). */
const CLOSING_MS = 1000;
/** The place gone to under «Крупно» and where that left the view; null once the page was scrolled from there or «Крупно» is long closed. */
let gone: { show: () => void; x: number; y: number } | null = null;
/** Whether the page goes to a place at once now, not smoothly. */
let atOnce = false;

/** The room the pages have; a pinch does not change it. */
function room(): Room {
    return { width: document.documentElement.clientWidth, height: document.documentElement.clientHeight };
}

function same(one: Room, other: Room): boolean {
    return one.width === other.width && one.height === other.height;
}

/** The pages were laid out in the room they have now. */
export function laidOut(): void {
    laid = room();
}

/** The page scrolled: its view's top, and whether it left the place gone to, unless the pages have another room than they were laid out in. */
export function noteTop(): void {
    if (same(room(), laid)) {
        top = window.scrollY;
        if (gone !== null && Math.hypot(window.scrollX - gone.x, window.scrollY - gone.y) > 1) {
            gone = null;
        }
    }
}

/** The page scrolls to `to`: smoothly, or at once while a place gone to under «Крупно» is shown (`goThere`). */
export function goTo(to: number): void {
    window.scrollTo({ top: to, behavior: atOnce ? "instant" : "smooth" });
}

/**
 * A place is gone to, `show` bringing it into view. Under «Крупно», which hides the notes, at once, and again in the room
 * that closing it gives them (its lanes leave them a third of it), until the page is scrolled elsewhere.
 * `forgetGone` ends it.
 */
export function goThere(show: () => void): void {
    gone = null;
    if (state.focus) {
        showAtOnce(show);
    } else {
        show();
    }
}

/** The place gone to under «Крупно» is not shown again: other pages are there. */
export function forgetGone(): void {
    gone = null;
}

/** «Крупно» closed: a timer forgets the place gone to under it once the room its closing gives must be there. */
export function forgetGoneSoon(): void {
    const closing = gone;
    if (closing !== null) {
        setTimeout(() => {
            // Under «Крупно» opened again meanwhile another place may have been gone to.
            if (gone?.show === closing.show) {
                gone = null;
            }
        }, CLOSING_MS);
    }
}

function showAtOnce(show: () => void): void {
    atOnce = true;
    show();
    atOnce = false;
    gone = { show, x: window.scrollX, y: window.scrollY };
}

/**
 * Before the pages are laid out again in another room: what brings, after it, the same place of the same system to the
 * view's top. The page's very top stays the top. Where the pages end too soon for that, room is held under them; not
 * after a turn of the iPad, which makes both sides of the room others: there the notes fill the screen. `within`: the
 * room is the same and the systems will lie elsewhere (page-unread.ts).
 */
export function keepTop(within = false): () => void {
    const now = room();
    if (!within && same(now, laid)) {
        return keepView;
    }
    const spans = () => (state.geometry === null ? [] : systemSpans(state.geometry.systems, state.geometry.bars, pagesOfView()));
    // In the same room the page stands where it is scrolled now, told or not yet.
    const from = within ? window.scrollY : top;
    const place = from > 0 ? anchorAt(spans(), from) : null;
    const turned = now.width !== laid.width && now.height !== laid.height;
    return () => {
        const to = Math.max(0, (place === null ? null : lineOf(spans(), place)) ?? 0);
        holdView(turned ? 0 : to);
        keepView(to);
        if (gone !== null) {
            showAtOnce(gone.show);
        }
        top = window.scrollY;
    };
}
