// The notes stay before the musician's eyes when they get another room (a panel beside them gone or back, Split View; behavior.md,
// «Боковая панель»): the pages change their scale with it, and the system with the chosen place, or without one with the cursor,
// stands at the height of the screen it stood at (#1351; page-kept-line.ts); where neither is in view, and as the iPad is
// turned, the first system stays the first. The scroll alone cannot: a page grown smaller ends sooner and begins lower, so
// clean paper is held under it (`holdView`) and over it (`over`). The view's top is noted as the page scrolls, in the room
// the pages were laid out in: by the time the new size is told, the browser may have moved a page grown shorter.
import { anchorAt, lineOf, systemSpans } from "../view-anchor.js";
import { state } from "./page-state.js";
import { holdView } from "./page-foot.js";
import { keepView, pagesOfView } from "./page-turning.js";
import { heldOver, holdOver, keptLine, noteBoxes, setOver, stoodAt } from "./page-kept-line.js";
import { moveFrom } from "./page-motion.js";

interface Room {
    width: number;
    height: number;
}

/** The view's top and left, in the document's pixels, and the room the pages were laid out in. */
let top = 0;
let left = 0;
let laid: Room = { width: 0, height: 0 };
/** The new room of the notes comes with the closing of «Ноты крупно»; one this much later, in ms, is another matter (a panel, a turn). */
const CLOSING_MS = 1000;
/** The place gone to under «Ноты крупно» and where that left the view; null once the page was scrolled from there or «Ноты крупно» is long closed. */
let gone: { show: () => void; x: number; y: number } | null = null;
/** The place the page goes to smoothly, on its way until `until`: another room meanwhile (the falling notes' window closed for it) stops the scroll. */
let going: { show: () => void; until: number } | null = null;
/** Whether the page goes to a place at once now, not smoothly. */
let atOnce = false;

/** The room the pages have; a pinch does not change it. */
function room(): Room {
    return { width: document.documentElement.clientWidth, height: document.documentElement.clientHeight };
}

function same(one: Room, other: Room): boolean {
    return one.width === other.width && one.height === other.height;
}

/** Whether the pages have another room than they were laid out in; not before they are first laid out. */
export function newRoom(): boolean {
    return laid.width > 0 && !same(room(), laid);
}

/** The pages were laid out in the room they have now. */
export function laidOut(): void {
    laid = room();
    noteBoxes();
}

/** The page scrolled: its view's top, and whether it left the place gone to, unless the pages have another room than they were laid out in. */
export function noteTop(): void {
    if (same(room(), laid)) {
        top = window.scrollY;
        left = window.scrollX;
        if (gone !== null && Math.hypot(window.scrollX - gone.x, window.scrollY - gone.y) > 1) {
            gone = null;
        }
    }
}

/** The page scrolls to `to`: smoothly, or at once while a place gone to under «Ноты крупно» is shown (`goThere`). */
export function goTo(to: number): void {
    window.scrollTo({ top: to, behavior: atOnce ? "instant" : "smooth" });
}

/**
 * A place is gone to, `show` bringing it into view. Under «Ноты крупно», which hides the notes, at once, and again in the room
 * that closing it gives them, until the page is scrolled elsewhere; else smoothly,
 * and at once again in another room that comes on its way. `forgetGone` ends both.
 */
export function goThere(show: () => void): void {
    gone = null;
    going = null;
    if (state.focus) {
        showAtOnce(show);
    } else {
        going = { show, until: performance.now() + CLOSING_MS };
        show();
    }
}

/** Other pages are there: the place gone to under «Ноты крупно» is not shown again, and there is no way back to how the former ones stood. */
export function forgetGone(): void {
    gone = null;
    going = null;
    stood = null;
}

/** «Ноты крупно» closed: a timer forgets the place gone to under it once the room its closing gives must be there. */
export function forgetGoneSoon(): void {
    const closing = gone;
    if (closing !== null) {
        setTimeout(() => {
            // Under «Ноты крупно» opened again meanwhile another place may have been gone to.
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

/** How the notes stood in the room before this one (`was`), and how in this one as they came to it: until they are moved, the way back is known. */
interface Stood {
    was: { room: Room; top: number; over: number };
    top: number;
    page: number | undefined;
    key: number | undefined;
}
let stood: Stood | null = null;

/**
 * Before the pages are laid out again in another room, lays the clean paper over them: what brings, after it, the line kept to
 * its height on the screen, else the same place of the same system to the view's top. The page's very top stays the top, and
 * back in the room before, the notes stand as they stood there, if nobody moved them nor chose another line meanwhile. Where
 * the pages end too soon for that, room is held under them; not after a turn of the iPad, which makes both sides of the room
 * others: there the notes fill the screen. `within`: the room is the same and the systems will lie elsewhere (page-unread.ts).
 */
export function keepTop(within = false): () => void {
    const now = room();
    if (!within && same(now, laid)) {
        return keepView;
    }
    const spans = () => (state.geometry === null ? [] : systemSpans(state.geometry.systems, state.geometry.bars, pagesOfView()));
    // In the same room the page stands where it is scrolled now, told or not yet.
    const from = within ? window.scrollY : top;
    const turned = now.width !== laid.width && now.height !== laid.height;
    const line = within || turned ? null : keptLine(from, laid.height);
    const place = line?.place ?? (from > 0 ? anchorAt(spans(), from) : null);
    const mine = { page: pagesOfView()?.first, key: line?.place.key };
    const back = !within && stood !== null && same(now, stood.was.room) && Math.abs(from - stood.top) <= 1
        && stood.page === mine.page && stood.key === mine.key ? stood.was : null;
    const was = { room: laid, top: from, over: heldOver() };
    const seen = within || turned ? null : stoodAt(line?.page, left, from);
    const over = within || back !== null ? null : holdOver(line);
    if (back !== null) {
        setOver(back.over);
    }
    return () => {
        const kept = Math.max(0, ((place === null ? null : lineOf(spans(), place)) ?? 0) - (over?.at ?? 0));
        const to = back?.top ?? (over?.whole === true ? 0 : kept);
        holdView(turned ? 0 : to);
        keepView(to);
        if (gone !== null) {
            showAtOnce(gone.show);
        } else if (going !== null && performance.now() < going.until) {
            showAtOnce(going.show);
            gone = null;
        }
        top = window.scrollY;
        left = window.scrollX;
        if (seen !== null) {
            moveFrom(seen);
        }
        stood = within ? stood : { was, top, ...mine };
    };
}
