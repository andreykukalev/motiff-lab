// «По страницам» on the iPad's score page (decision record 0036 section 3, the spec score-reading section 4; rules in
// ../page-turn.ts): the pages stand in one row (score.css, `data-turning`), each view, a page or two side by side, exactly
// in the room and the next out of sight beside it, so a turn only scrolls the row to the next view at once: nothing is
// laid out again, however long the piece (the spec's check 8). The view shown is this module's; Swift turns it
// (`turn`, from a key, a pedal or VoiceOver), and no tap does: the screen's edge is the sheet's (sheet-taps.ts). A
// finger moves the row itself, one indivisible page under it (Andrei, 2026-11-29, v1.7.1): the browser scrolls it and
// lets it go on the nearest view (score.css's snapping), and once it rests the view it rests on is the one shown (page-row-rest.ts).
// One page, whole or at its last screen across the width, turns first to the next one's top half over it, where the
// player keeps that (page-ahead.ts, v1.7 e-5), and a place gone to opens the view that holds it (`showPlace`); while the
// music plays the view follows it (page-following.ts). While the player has zoomed in, the row is free to look round; at
// the chosen size it comes back to the nearest view.
import { aheadStep, outOfSight, pageViewOf, placeSeen, restingTop, type RowPlace, turnedTo, type PageSize, type PageView, viewPages, viewStart, withinView } from "../page-turn.js";
import type { PageCommands } from "../page-contract.js";
import { READING_LINE_PX } from "./page-state.js";
import { inView, layout, roomInView } from "./page-layout.js";
import { showPage } from "./page-navigation.js";
import { aheadCovers, aheadShown, hideAhead, partOn, showAhead, type AheadPart } from "./page-ahead.js";
import { turnedByHand } from "./page-following.js";
import { heldReach, ownReach, releaseFoot } from "./page-foot.js";
import { setFallSheet, standUpper } from "./page-fall-sheet.js";
import { lineAround, topFor } from "./page-whole-line.js";
import { stepWithin } from "./page-cut-line.js";
import { goTo, rideTo, scrollView } from "./page-top.js";
import { reachOf, viewTaller } from "./page-view-reach.js";
import { heldOver, layOutWithoutOver, releaseOver } from "./page-kept-line.js";
import { firstAt } from "./page-pair.js";
import { changeView } from "./page-view-change.js";
import { travel } from "./page-travel.js";
import { restNow } from "./page-row-rest.js";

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

/** The pages of the view that holds page `of` (the one shown) while the pages turn; undefined in «Лентой», where every page is. */
export function pagesOfView(of = first): { first: number; last: number } | undefined {
    return turningPages() && chosen !== null ? viewPages(of, pages().length, chosen.size) : undefined;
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
    const next = pageViewOf(given);
    const kept = turningPages() ? firstAt(first, chosen?.size, next.size) : Math.max(1, inView().first);
    const fall = given.fall === "wide" || given.fall === "tall" ? given.fall : null;
    const otherSheet = setFallSheet(fall);
    const same = chosen !== null && chosen.turning === next.turning && chosen.size === next.size && !otherSheet;
    const other = turningPages() !== (next.turning === "pages");
    const show = (): void => {
        hideAhead();
        chosen = next;
        if (!same) {
            releaseFoot();
            releaseOver();
            document.body.dataset.turning = next.turning;
            document.body.dataset.size = next.size;
            layout();
        }
        if (fall !== null) {
            if (!same) {
                standUpper();
            }
        } else if (turningPages()) {
            // Told again as a panel comes or goes: the page stays where it is.
            showView(kept, same ? window.scrollY : 0);
        } else if (!same) {
            showPage({ page: kept, instant: true });
        }
    };
    // The first view a piece is told, as it opens, is no change of one, and over the falling notes it is their two lines that stand.
    if (same || chosen === null || fall !== null || pages().length === 0) {
        show();
    } else {
        changeView(show, kept, other);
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
        // A page taller than the room begins at its top; one whole in it stands where the one before stood.
        top = viewTaller(viewFrom(page)) ? layOutWithoutOver(top) : top;
    }
    const placed = placeView(page, top);
    hideAhead();
    return placed;
}

/** Whether the room is still as wide as where the view shown was placed. */
export function placedInRoom(): boolean {
    return window.innerWidth === placedWidth;
}

/** The view shown scrolled to `top` within itself, where it is taller than the room or has room held under it; nothing in «Лентой». */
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
    const view = viewFrom(first);
    const left = view[0].getBoundingClientRect().left;
    const right = view[view.length - 1].getBoundingClientRect().right;
    const taller = viewTaller(view);
    // A finger moves the row up and down only on a view taller than the room (score.css `data-taller`).
    document.body.toggleAttribute("data-taller", taller);
    // The view's pages centred in the room: the row's gaps keep its neighbours out of sight (score.css). A row already
    // there is left alone, so the browser's snapping to the same view never meets a scroll of a fraction of a pixel.
    const to = { left: window.scrollX + (left + right) / 2 - window.innerWidth / 2, top: taller ? Math.min(top, lowestTop()) : 0 };
    if (Math.abs(to.left - window.scrollX) >= 1 || Math.abs(to.top - window.scrollY) >= 1) {
        scrollView(to);
    }
    return true;
}

/** The pages of the view that holds page `from`, while the pages turn. */
function viewFrom(from: number): HTMLElement[] {
    const all = pages();
    const { first: start, last } = viewPages(from, all.length, chosen?.size ?? "page");
    return all.slice(start - 1, last);
}

/** How far down the view that begins with page `from` (the one shown) reaches (`reachOf`); «Лентой» it is the document's own end. */
export function viewReach(from = first): number {
    const all = pages();
    if (!turningPages() || all.length === 0) {
        return Math.max(ownReach(), heldReach());
    }
    return reachOf(viewFrom(from), all);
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
    const { size } = chosen;
    let moved = false;
    travel(() => {
        releaseFoot();
        moved = turnView(Number(by) || 0, all.length, size);
    });
    // E-score-21: a turn by hand holds the view while the music plays, until the next Play or a touch on the playhead.
    if (moved && by !== 0) {
        turnedByHand();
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
    const step = withinView(window.scrollY, stepWithin(half.turn), lowestTop(), half.turn);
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
    return partOn(element, page, roomInView(), chosen.size === "width" ? lowestTop(page) : null, heldOver());
}

/** The next page's top half over the view's page as `part` parts it; a tap on it shows the next page whole, as a turn by hand. */
export function showNextAhead(part: AheadPart): void {
    const all = pages();
    showAhead(all[first - 1], first, all[first], part, () => {
        travel(() => showView(first + 1));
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
        rideTo(() => showView(page, topFor(place, roomInView(), page)));
        return true;
    }
    if (!viewTaller(viewFrom(first))) {
        return true;
    }
    const line = lineAround(place, page);
    const view = { top: window.scrollY, room: roomInView(), reading: READING_LINE_PX };
    const target = Math.min(Math.max(0, restingTop(place, line, view)), lowestTop());
    if (!placeSeen(place, line, view, share) && Math.abs(target - window.scrollY) > 1) {
        goTo(target);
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
        scrollView({ top });
    }
}
