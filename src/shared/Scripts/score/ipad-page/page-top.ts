// The notes stay before the musician's eyes when they get another room (a panel beside them gone or back, Split View; behavior.md,
// «Боковая панель»): the pages change their scale with it, and the system with the chosen place, or without one with the cursor,
// stands at the height of the screen it stood at (#1351; page-kept-line.ts), as the iPad is turned at the same share of it;
// where neither is in view, the first system stays the first. The scroll alone cannot: a page grown smaller ends sooner and begins lower, so
// clean paper is held under it (`holdView`) and over it (`over`). The view's top is noted as the page scrolls, in the room
// the pages were laid out in, and at once where the page goes to a place without a scroll on its way (`scrollView`): by the time the new size is told, the browser may have moved a page grown shorter.
import { anchorAt, type AnchorSpan, lineOf, systemSpans } from "../view-anchor.js";
import { state } from "./page-state.js";
import { holdView } from "./page-foot.js";
import { keepView, pagesOfView } from "./page-turning.js";
import { fallStands, standUpper } from "./page-fall-sheet.js";
import { heldOver, holdOver, type KeptLine, keptLine, noteBoxes, setOver, stoodAt, wholeInRoom } from "./page-kept-line.js";
import { moveFrom } from "./page-motion.js";
import { travel } from "./page-travel.js";

interface Room {
    width: number;
    height: number;
}

/** The view's top and left, in the document's pixels, and the room the pages were laid out in. */
let top = 0;
let left = 0;
let laid: Room = { width: 0, height: 0 };
/** Another room of the notes that comes this much later than a place was gone to, in ms, is another matter (a panel, a turn). */
const GOING_MS = 1000;
/** The place the page goes to, on its way until `until`: another room meanwhile (the falling notes' window closed for it) puts it elsewhere. */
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

/** The page scrolled: its view's top, unless the pages have another room than they were laid out in. */
export function noteTop(): void {
    if (same(room(), laid)) {
        top = window.scrollY;
        left = window.scrollX;
    }
}

/** The page scrolls its view to `to` at once. Its new top is noted here: where the room changes before the next frame, the scroll is told only in the new room, and the notes would be kept as they stood before it. */
export function scrollView(to: { left?: number; top: number }): void {
    window.scrollTo({ ...to, behavior: "instant" });
    noteTop();
}

/** `show` brings the view to a place gone to: seen on its way (page-travel.ts), or at once while it is shown again in another room (`goThere`). */
export function rideTo(show: () => void): void {
    (atOnce ? show : () => travel(show))();
}

/** The page goes to `to` (`rideTo`). */
export function goTo(to: number): void {
    rideTo(() => { scrollView({ top: to }); });
}

/**
 * A place is gone to, `show` bringing it into view: smoothly, and at once again in another room that comes on its way.
 * `forgetGone` ends it.
 */
export function goThere(show: () => void): void {
    going = { show, until: performance.now() + GOING_MS };
    show();
}

/** Other pages are there: the place gone to is not shown again, and there is no way back to how the former ones stood. */
export function forgetGone(): void {
    going = null;
    stood = null;
}

function showAtOnce(show: () => void): void {
    atOnce = true;
    show();
    atOnce = false;
}

/** How the notes stood in the room before this one (`was`), and how in this one as they came to it: until they are moved, the way back is known. */
interface Stood {
    was: { room: Room; top: number; over: number };
    top: number;
    page: number | undefined;
    key: number | undefined;
}
let stood: Stood | null = null;

/** Where the line kept stands after a turn of the iPad, from the view's top: the same share of the screen down as in a room `before` high, whole over its foot. */
function turnedAt({ at, place }: KeptLine, before: number, spans: readonly AnchorSpan[]): number {
    const line = spans.find((span) => span.key === place.key);
    const high = line === undefined ? 0 : line.bottom - line.top;
    return Math.max(0, Math.min(at * room().height / before, room().height - high));
}

/**
 * Before the pages are laid out again in another room, lays the clean paper over them: what brings, after it, the line kept to
 * its height on the screen, else the same place of the same system to the view's top. The page's very top stays the top, and
 * back in the room before, the notes stand as they stood there, if nobody moved them nor chose another line meanwhile. Where
 * the pages end too soon for that, room is held under them; not after a turn of the iPad, which makes both sides of the room
 * others: there the notes fill the screen, the line kept the same share of it down. `within`: the room is the same and the systems will lie elsewhere (page-layout.ts
 * `layoutInView`); then no paper is laid, and the line stands as near to its height as the pages reach. Over the falling notes the upper
 * of the two lines stays at the view's top (page-fall-sheet.ts).
 */
export function keepTop(within = false): () => void {
    const now = room();
    if (!within && same(now, laid)) {
        return keepView;
    }
    if (!within && fallStands()) {
        return standUpper;
    }
    const spans = () => (state.geometry === null ? [] : systemSpans(state.geometry.systems, state.geometry.bars, pagesOfView()));
    // In the same room the page stands where it is scrolled now, told or not yet.
    const from = within ? window.scrollY : top;
    const turned = now.width !== laid.width && now.height !== laid.height;
    const line = keptLine(from, laid.height);
    const place = line?.place ?? (from > 0 ? anchorAt(spans(), from) : null);
    const mine = { page: pagesOfView()?.first, key: line?.place.key };
    const back = !within && stood !== null && same(now, stood.was.room) && Math.abs(from - stood.top) <= 1
        && stood.page === mine.page && stood.key === mine.key ? stood.was : null;
    const was = { room: laid, top: from, over: heldOver() };
    const seen = within ? null : stoodAt(line?.page, left, from);
    const over = within || back !== null ? null : holdOver(turned ? null : line);
    if (back !== null) {
        setOver(back.over);
    }
    return () => {
        const height = turned && line !== null ? turnedAt(line, was.room.height, spans()) : (within ? line : over)?.at ?? 0;
        const kept = Math.max(0, ((place === null ? null : lineOf(spans(), place)) ?? 0) - height);
        const to = back?.top ?? (over?.whole === true || (within && line !== null && wholeInRoom(line.page)) ? 0 : kept);
        holdView(turned ? 0 : to);
        keepView(to);
        if (going !== null && performance.now() < going.until) {
            showAtOnce(going.show);
        }
        top = window.scrollY;
        left = window.scrollX;
        if (seen !== null) {
            moveFrom(seen);
        }
        stood = within ? stood : { was, top, ...mine };
    };
}
