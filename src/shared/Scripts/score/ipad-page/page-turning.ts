// «По страницам» on the iPad's score page (decision record 0036 section 3, the spec score-reading section 4; rules in
// ../page-turn.ts): the pages stand in one row (score.css, `data-turning`), each view, a page or two side by side, exactly
// in the room and the next out of sight beside it, so a turn only scrolls the row to the next view at once: nothing is
// laid out again, however long the piece (the spec's check 8). The view shown is this module's; Swift turns it
// (`turn`, from a key, a pedal or VoiceOver), and no tap does: the screen's edge is the sheet's (sheet-taps.ts). A
// finger moves the row itself, one indivisible page under it (Andrei, 2026-11-29, v1.7.1): the browser scrolls it and
// lets it go on the nearest view (score.css's snapping), and once it rests the view it rests on is the one shown.
// One page, whole or at its last screen across the width, turns first to the next one's top half over it, where the
// player keeps that (page-ahead.ts, v1.7 e-5), and a place gone to opens the view that holds it (`showPlace`); while the
// music plays the view follows it (page-following.ts). While the player has zoomed in, the row is free to look round; at
// the chosen size it comes back to the nearest view.
import { aheadStep, nearestView, outOfSight, pageViewOf, placeSeen, restingTop, restingView, type RowPlace, turnedTo, type PageSize, type PageView, viewPages, viewStart, withinView } from "../page-turn.js";
import type { PageCommands } from "../page-contract.js";
import { token } from "../../layout/tokens.js";
import { READING_LINE_PX, state } from "./page-state.js";
import { inView, layout, roomInView } from "./page-layout.js";
import { showPage } from "./page-navigation.js";
import { aheadCovers, aheadShown, hideAhead, hideAheadScrolledAway, partOn, showAhead, type AheadPart } from "./page-ahead.js";
import { turnedByHand } from "./page-following.js";
import { clearFoot, footHeld, heldReach, ownReach, releaseFoot } from "./page-foot.js";
import { lineAround, topFor } from "./page-whole-line.js";
import { stepForward } from "./page-cut-line.js";

/** What Swift chose; null while it has said nothing, which is the continuous document as before. */
let chosen: PageView | null = null;
/** The first page of the view shown, from 1. */
let first = 1;
/** The room's width the view shown was placed at: a scroll at another (a turn of the iPad) never chooses the view. */
let placedWidth = 0;

/** Whether the pages turn one view at a time. */
export function turningPages(): boolean {
    return chosen?.turning === "pages";
}

function pages(): HTMLElement[] {
    return [...document.querySelectorAll<HTMLElement>("#pages > .page")];
}

/** Whether the player zoomed in with a pinch: then the row is theirs to look round. */
export function zoomed(): boolean {
    return (window.visualViewport?.scale ?? 1) > 1.01;
}

/** The pages of the view shown while the pages turn; undefined in «Лентой», where every page is. */
export function pagesOfView(): { first: number; last: number } | undefined {
    return turningPages() && chosen !== null ? viewPages(first, pages().length, chosen.size) : undefined;
}

/**
 * The view shown while the pages turn at the chosen size: its first page (from 1), the size and how many pages there
 * are; null in «Лентой», with no pages, or zoomed in.
 */
export function viewAtSize(): { first: number; size: PageSize; count: number } | null {
    const count = pages().length;
    return !turningPages() || chosen === null || count === 0 || zoomed() ? null : { first, size: chosen.size, count };
}

/**
 * «Вид страницы» chosen (Swift's PageViewSettings.Shown): «По страницам» lays the pages in one row at the size, «Лентой»
 * as the continuous document of before. The page in view stays in view.
 */
export function pageView(given: Parameters<PageCommands["pageView"]>[0]): void {
    hideAhead();
    const next = pageViewOf(given);
    const kept = turningPages() ? first : Math.max(1, inView().first);
    const same = chosen !== null && chosen.turning === next.turning && chosen.size === next.size;
    chosen = next;
    if (!same) {
        releaseFoot();
        document.body.dataset.turning = next.turning;
        document.body.dataset.size = next.size;
        layout();
    }
    if (turningPages()) {
        showView(kept);
    } else if (!same) {
        showPage({ page: kept, instant: true });
    }
}

/**
 * The view holding `page` (from 1; past the last, the last, as after the notes were engraved again on fewer pages) shown
 * whole at `top`, at once; false in «Лентой» or with no pages. The half goes once the view is in place, so what is told
 * of it (the selection's menu, E-score-26) sees the new view, not the one before for a frame.
 */
export function showView(page: number, top = 0): boolean {
    if (turningPages() && page !== first) {
        releaseFoot();
    }
    const placed = placeView(page, top);
    hideAhead();
    clearFoot();
    return placed;
}

/** The view shown scrolled to `top` within itself, where it is taller than the room or the strip has room under it; nothing in «Лентой». */
export function placeWithin(top: number): void {
    placeView(first, top);
}

/**
 * The view holding `page` brought to the room's middle at `top` (only where it is taller than the room), the next page's
 * top half over it kept if it shows.
 */
function placeView(page: number, top: number): boolean {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return false;
    }
    first = viewStart(page, all.length, chosen.size);
    placedWidth = window.innerWidth;
    const { last } = viewPages(first, all.length, chosen.size);
    const left = all[first - 1].getBoundingClientRect().left;
    const right = all[last - 1].getBoundingClientRect().right;
    const taller = viewTaller(all, last);
    // A finger moves the row up and down only on a view taller than the room (score.css `data-taller`).
    document.body.toggleAttribute("data-taller", taller);
    // The view's pages centred in the room: the row's gaps keep its neighbours out of sight (score.css). A row already
    // there is left alone, so the browser's snapping to the same view never meets a scroll of a fraction of a pixel.
    const to = { left: window.scrollX + (left + right) / 2 - window.innerWidth / 2, top: taller ? Math.min(top, lowestTop()) : 0 };
    if (Math.abs(to.left - window.scrollX) >= 1 || Math.abs(to.top - window.scrollY) >= 1) {
        window.scrollTo({ ...to, behavior: "instant" });
    }
    return true;
}

/**
 * Whether the view shown, its pages from `first` to `last` of `all`, is taller than the room: only then does it scroll
 * within itself. A view whole in the room rests at its top whatever place is asked for on it, though the document may
 * reach below the room (an overlay laid lower, as WebKit showed): else it would show below its pages. With room under it
 * for the open strip (page-foot.ts) it scrolls too.
 */
function viewTaller(all: readonly HTMLElement[], last: number): boolean {
    return footHeld() || all.slice(first - 1, last).some((element) => element.getBoundingClientRect().height > roomInView() + 1);
}

/**
 * How far down the view that begins with page `from` (the one shown) reaches, in the document's pixels, with the room held
 * under it. The row is as high as its longest page, and one with a place not read (page-unread.ts) is longer than the
 * others: a view of shorter pages ends sooner by the difference, one that fits at the room's foot. «Лентой» it is the document's own end.
 */
export function viewReach(from = first): number {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return Math.max(ownReach(), heldReach());
    }
    const heights = all.map((element) => element.getBoundingClientRect().height);
    const shown = viewPages(from, all.length, chosen.size);
    const shorter = Math.max(...heights) - Math.max(...heights.slice(shown.first - 1, shown.last));
    return Math.max(ownReach() - shorter, heldReach(), window.innerHeight);
}

/** The lowest the view that begins with page `from` (the one shown) scrolls to within itself. */
export function lowestTop(from = first): number {
    return Math.max(0, viewReach(from) - window.innerHeight);
}

/**
 * Turns `by` views forward (1) or back (-1), or brings the view shown back (0): a view taller than the room scrolls
 * within itself first (`withinView`). False when nothing moved: «Лентой», or the first or last view.
 */
export function turn({ by }: Parameters<PageCommands["turn"]>[0]): boolean {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return false;
    }
    // A key or a pedal right after a finger let the row go: the row comes to rest first (`settle`, not waiting for its
    // timer), so the turn goes from the view the player sees, not the one the finger left (E-score-28).
    restNow();
    releaseFoot();
    const moved = turnView(Number(by) || 0, all.length, chosen.size);
    // E-score-21: a turn by hand holds the view while the music plays, until the next Play or a touch on the playhead.
    if (moved && by !== 0) {
        turnedByHand();
    }
    // Nothing to turn to: the view stands as it stood, the cursor's line above the open strip.
    if (!moved) {
        clearFoot();
    }
    return moved;
}

function turnView(by: number, count: number, size: PageSize): boolean {
    // One page, whole or at its last screen: forward first shows the next one's top half over it, back from that shows the
    // page as it was.
    const part = aheadPart(first);
    const half = aheadStep(aheadShown(), by, part !== null);
    if (half.turn === 0 && half.half !== aheadShown()) {
        if (half.half && part !== null) {
            showNextAhead(part);
        } else {
            hideAhead();
        }
        return true;
    }
    // A view taller than the room scrolls by what shows above the roll's drawer, when it is open.
<<<<<<< HEAD
    const step = withinView(window.scrollY, half.turn > 0 ? stepForward() : roomInView(), end, half.turn);
=======
    const step = withinView(window.scrollY, roomInView(), lowestTop(), half.turn);
>>>>>>> claude/v20-beside-alone
    const next = turnedTo(first, step.turn, count, size);
    if (step.turn !== 0 && next === first) {
        return false;
    }
    const before = { x: window.scrollX, y: window.scrollY };
    if (step.turn === 0) {
        placeView(next, step.top);
    } else {
        // Back goes to the end of the view before, which may be another than this one's.
        showView(next, step.turn < 0 ? lowestTop(next) : step.top);
    }
    return window.scrollX !== before.x || window.scrollY !== before.y;
}

/**
 * Where the halves of `page` part for the half page ahead, in the document's pixels: only where the player keeps it on,
 * with one page to a view and a page after it, at the chosen size (not zoomed in, E-score-24), and where the next page's
 * top shows uncut. At «Страница» the page is whole in the room (not under the roll's drawer); at «По ширине» it is at its
 * last screen. Else null, and it scrolls or turns whole.
 */
export function aheadPart(page: number): AheadPart | null {
    const all = pages();
    const element = all[page - 1];
    if (chosen === null || !chosen.ahead || chosen.size === "two" || element === undefined || page >= all.length || zoomed()) {
        return null;
    }
    return partOn(element, page, roomInView(), chosen.size === "width" ? lowestTop(page) : null);
}

/** The next page's top half over the view's page as `part` parts it; a tap on it shows the next page whole, as a turn by hand. */
export function showNextAhead(part: AheadPart): void {
    const all = pages();
    showAhead(all[first - 1], first, all[first], part, () => {
        showView(first + 1);
        turnedByHand();
    });
}

/**
 * «По страницам»: a place on `page` (from 1), from `top` to `bottom` in the document's pixels, brought into sight (spec
 * §4.1: the selection, the playhead, the marks, the Contents, Insights, ДНК, «Проверить» open the view that holds it). A
 * view that does not hold it, or holds it under the next page's top half, gives way to the one that does, whole; only a
 * view taller than the room scrolls to it, its system whole (`restingTop`), unless it is seen within `share` of the room
 * (`placeSeen`). False in «Лентой».
 */
export function showPlace(page: number, top: number, bottom: number, share = 1): boolean {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return false;
    }
    const { last } = viewPages(first, all.length, chosen.size);
    const place = { top, bottom };
    if (page < first || page > last || aheadCovers(page, top)) {
        showView(page, topFor(place, roomInView(), page));
        return true;
    }
    if (!viewTaller(all, last)) {
        return true;
    }
    const line = lineAround(place, page);
    const view = { top: window.scrollY, room: roomInView(), reading: READING_LINE_PX };
    const target = Math.min(Math.max(0, restingTop(place, line, view)), lowestTop());
    if (!placeSeen(place, line, view, share) && Math.abs(target - window.scrollY) > 1) {
        window.scrollTo({ top: target, behavior: "smooth" });
    }
    return true;
}

/** Whether every one of `places` is out of sight across the row while the pages turn: beside the view, or under the next page's top half (`outOfSight`). */
export function besideView(places: readonly RowPlace[]): boolean {
    return turningPages() && outOfSight(places, window.scrollX, window.innerWidth, aheadCovers);
}

/**
 * After a new layout (a turn of the iPad, Split View, a panel beside the notes that comes or goes): the view shown stays in
 * view, whole (E-score-23), and where it is taller than the room, as «Лентой» is, scrolled to `top`.
 */
export function keepView(top = window.scrollY): void {
    if (turningPages()) {
        showView(first, top);
    } else if (Math.abs(top - window.scrollY) >= 1) {
        window.scrollTo({ top, behavior: "instant" });
    }
}

/** The timer of the row coming to rest on a view and the frame it then waits for (`settleSoon`); no timer, and the row rests. */
let settling = 0;
let settlingFrame = 0;
/**
 * Whether the player moved the row since it last came to rest (a finger on the page, a wheel or a trackpad): only then
 * does it rest on another view, turned to by hand.
 */
let touched = false;
/** A stroke of the pen being written: the row stays under it (#521 10), however it was left. */
let writingOn = false;

/**
 * A stroke of the pen began (`on`) or ended (page-sounding.ts `writing`): while it is written the row does not come to rest
 * on another view, so the stroke stays on its bars; once it ends it comes to rest as after any scroll.
 */
export function holdTurningWhileWriting(on: boolean): void {
    writingOn = on;
    if (!on) {
        settleSoon();
    }
}

/** The row comes to rest at once when its timer (`settleSoon`) still runs or the frame after it is waited for; nothing when neither. */
function restNow(): void {
    if (settling === 0) {
        return;
    }
    stopSettling();
    settle();
}

/**
 * Starts the timer after which the row, standing still, comes to rest on the nearest view (`settle`). It then waits for the
 * next frame, which brings where the browser has the row by now: with the frames late, the timer alone would read the row
 * where the finger found it, take the drag for one that led nowhere and bring the page turned to back (E-score-29).
 */
function settleSoon(): void {
    stopSettling();
    settling = window.setTimeout(() => {
        settlingFrame = window.requestAnimationFrame(settle);
    }, parseFloat(token("t-base")) || 0);
}

/** The timer stopped, and the frame after it no longer waited for. */
function stopSettling(): void {
    window.clearTimeout(settling);
    window.cancelAnimationFrame(settlingFrame);
    settling = 0;
}

/**
 * The row standing still at the chosen size, with no finger on it and no stroke being written: the view it rests on
 * (`restingView`: the nearest when the player moved the row, a turn by hand, E-score-21; else the one shown, whatever
 * scrolled the row) is brought exactly into the room (the browser's snapping has put it there already when it could).
 * Back on the view shown, the next page's top half over it stays.
 */
function settle(): void {
    settling = 0;
    const all = pages();
    if (!turningPages() || zoomed() || chosen === null || all.length === 0 || state.touching || writingOn) {
        return;
    }
    // The room's width changed since the view was placed (the iPad turning, its pages laid out again): the scroll that
    // brought this is the new layout's, not a turn; the view shown stays (walk run 49710589325: page 2 became 1).
    if (window.innerWidth !== placedWidth) {
        keepView();
        return;
    }
    const size = chosen.size;
    const count = viewStart(all.length, all.length, size);
    const centres = Array.from({ length: count }, (_, index) => {
        const { first: start, last } = viewPages(index + 1, all.length, size);
        return (all[start - 1].getBoundingClientRect().left + all[last - 1].getBoundingClientRect().right) / 2;
    });
    const rest = restingView(nearestView(centres, window.innerWidth / 2), first, touched);
    touched = false;
    if (rest === first) {
        placeView(rest, window.scrollY);
        return;
    }
    showView(rest, window.scrollY);
    turnedByHand();
}

/**
 * Listens to the pinch, the scroll and the fingers: a page scrolled within itself loses the next page's top half over it
 * (`hideAheadScrolledAway`); zoomed in, the row may be moved every way (`data-zoomed`); back at
 * the chosen size, or moved off a view by a finger or anything else, the nearest view comes back whole once the row stands
 * still and no finger is on it.
 */
export function listenTurning(): void {
    window.visualViewport?.addEventListener("resize", () => {
        document.body.toggleAttribute("data-zoomed", zoomed());
        settleSoon();
    });
    window.addEventListener("scroll", () => {
        hideAheadScrolledAway();
        if (turningPages() && !zoomed()) {
            settleSoon();
        }
    }, { passive: true });
    const fingers = (event: TouchEvent): void => {
        state.touching = event.touches.length > 0;
        touched ||= state.touching;
        if (!state.touching) {
            settleSoon();
        }
    };
    for (const name of ["touchstart", "touchend", "touchcancel"] as const) {
        window.addEventListener(name, fingers, { passive: true });
    }
    window.addEventListener("wheel", () => {
        touched = true;
    }, { passive: true });
}
