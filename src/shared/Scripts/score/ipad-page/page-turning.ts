// «По страницам» on the iPad's score page (decision record 0036 section 3, the spec score-reading section 4; rules in
// ../page-turn.ts): the pages stand in one row (score.css, `data-turning`), each view, a page or two side by side, exactly
// in the room and the next out of sight beside it, so a turn only scrolls the row to the next view at once: nothing is
// laid out again, however long the piece (the spec's check 8). The view shown is this module's; Swift turns it
// (`turn`, from a swipe, a key, a pedal or VoiceOver) and a tap within a finger's width of the screen's edge turns it here.
// One page whole turns first to the next one's top half over it, where the player keeps that (page-ahead.ts, v1.7 e-5).
// While the music plays the view follows it (`followPlaying`), and a place gone to opens the view that holds it
// (`showPlace`). While the player has zoomed in, the row is free to look round; at the chosen size it comes back to the
// nearest view.
import { aheadStep, edgeTurn, followed, nearestView, pageViewOf, turnedTo, type PageSize, type PageView, viewPages, viewStart, withinView } from "../page-turn.js";
import type { PageCommands } from "../page-contract.js";
import type { Playhead } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { READING_LINE_PX, state } from "./page-state.js";
import { inView, layout, roomInView } from "./page-layout.js";
import { showPage } from "./page-navigation.js";
import { aheadCovers, aheadShown, hideAhead, lineOn, showAhead } from "./page-ahead.js";

/** While the music plays, the system with the playhead keeps in the top third of a view taller than the room (spec §4.2). */
const FOLLOW_SHARE = 1 / 3;

/** What Swift chose; null while it has said nothing, which is the continuous document as before. */
let chosen: PageView | null = null;
/** The first page of the view shown, from 1. */
let first = 1;
/** The page the music played on when the view last followed it, from 1; null before it played. */
let playingOn: number | null = null;
/** The page the music was on when the player turned by hand while it played: until it goes on, the view is theirs. */
let heldOn: number | null = null;

/** Whether the pages turn one view at a time. */
export function turningPages(): boolean {
    return chosen?.turning === "pages";
}

function pages(): HTMLElement[] {
    return [...document.querySelectorAll<HTMLElement>("#pages > .page")];
}

/** Whether the player zoomed in with a pinch: then the row is theirs to look round. */
function zoomed(): boolean {
    return (window.visualViewport?.scale ?? 1) > 1.01;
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
 * whole at `top`, at once; false in «Лентой» or with no pages.
 */
export function showView(page: number, top = 0): boolean {
    hideAhead();
    return placeView(page, top);
}

/** The view holding `page` brought to the room's middle at `top`, the next page's top half over it kept if it shows. */
function placeView(page: number, top: number): boolean {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return false;
    }
    first = viewStart(page, all.length, chosen.size);
    const { last } = viewPages(first, all.length, chosen.size);
    const left = all[first - 1].getBoundingClientRect().left;
    const right = all[last - 1].getBoundingClientRect().right;
    // The view's pages centred in the room: the row's gaps keep its neighbours out of sight (score.css).
    window.scrollTo({ left: window.scrollX + (left + right) / 2 - window.innerWidth / 2, top, behavior: "instant" });
    return true;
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
    const moved = turnView(Number(by) || 0, all.length, chosen.size);
    // E-score-21: a turn by hand while the music plays wins until the music goes on to another page, or the next Play.
    if (moved && by !== 0) {
        heldOn = playingOn;
    }
    return moved;
}

function turnView(by: number, count: number, size: PageSize): boolean {
    // One page whole: forward first shows the next one's top half over it, back from that shows the page whole again.
    const line = aheadLine(first);
    const half = aheadStep(aheadShown(), by, line !== null);
    if (half.turn === 0 && half.half !== aheadShown()) {
        if (half.half && line !== null) {
            showNextAhead(line);
        } else {
            hideAhead();
        }
        return true;
    }
    const end = document.documentElement.scrollHeight - window.innerHeight;
    // A view taller than the room scrolls by what shows above the roll's drawer, when it is open.
    const step = withinView(window.scrollY, roomInView(), end, half.turn);
    const next = turnedTo(first, step.turn, count, size);
    if (step.turn !== 0 && next === first) {
        return false;
    }
    const before = { x: window.scrollX, y: window.scrollY };
    if (step.turn === 0) {
        placeView(next, step.top);
    } else {
        showView(next, step.top);
    }
    return window.scrollX !== before.x || window.scrollY !== before.y;
}

/**
 * Where the halves of `page` part for the half page ahead, in the document's pixels: only where the player keeps it on,
 * at «Страница» (one page whole), with a page after it, at the chosen size and whole in the room (not under the roll's
 * drawer); else null, and it turns whole.
 */
function aheadLine(page: number): number | null {
    const all = pages();
    const element = all[page - 1];
    if (chosen === null || !chosen.ahead || chosen.size !== "page" || element === undefined || page >= all.length || zoomed()) {
        return null;
    }
    return element.getBoundingClientRect().height > roomInView() + 1 ? null : lineOn(element, page);
}

/** The next page's top half over the view's page down to `line`; a tap on it shows the next page whole, as a turn by hand. */
function showNextAhead(line: number): void {
    const all = pages();
    showAhead(all[first - 1], first, all[first], line, () => {
        showView(first + 1);
        heldOn = playingOn;
    });
}

/**
 * «По страницам», while the music plays (spec §4.1, «При игре приложение листает само»; page-turn.ts `followed`): the view
 * follows the playhead `at`, the next page's top half over the page once the music is in its lower half, the next view
 * at once once it plays there; in a view taller than the room the system playing keeps in its top third. Nothing while
 * zoomed in, nor while the view is the player's (`heldOn`). Answers the top scrolled to, or null.
 */
export function followPlaying(at: Playhead | undefined): number | null {
    const count = pages().length;
    if (!turningPages() || chosen === null || count === 0 || zoomed() || at === undefined) {
        return null;
    }
    const page = at.bar.page;
    const line = aheadLine(page);
    const lower = line !== null && at.top >= line;
    const shown = followed({ first, half: aheadShown() }, page, lower, count, chosen.size, line !== null && !loopReturns(page, line), heldOn);
    playingOn = page;
    if (heldOn === page) {
        return null;
    }
    heldOn = null;
    if (!shown.half) {
        hideAhead();
    }
    if (shown.first !== first) {
        showView(shown.first, at.top - READING_LINE_PX);
    } else {
        showPlace(page, at.top, at.bottom, FOLLOW_SHARE);
    }
    if (shown.half && !aheadShown() && line !== null) {
        showNextAhead(line);
    }
    return window.scrollY;
}

/** Whether Цикл brings the music back to `page` above `line`: the next page's top half would come and go every round. */
function loopReturns(page: number, line: number): boolean {
    const loop = state.heads?.loop === true ? state.heads.selection : null;
    const start = loop ? state.geometry?.barAt(loop.start) : undefined;
    return start !== undefined && start.page === page && start.top < line;
}

/** After a new Play, or Back to playback: the view follows the music again at once. */
export function followTurnsAgain(): void {
    heldOn = null;
}

/**
 * «По страницам»: a place on `page` (from 1), from `top` to `bottom` in the document's pixels, brought into sight (spec
 * §4.1: the selection, the playhead, the marks, the Contents, Insights, ДНК, «Проверить» open the view that holds it). A
 * view that does not hold it, or holds it under the next page's top half, gives way to the one that does, whole; in a
 * view taller than the room it scrolls to it unless it lies within `share` of the room. False in «Лентой».
 */
export function showPlace(page: number, top: number, bottom: number, share = 1): boolean {
    const all = pages();
    if (!turningPages() || chosen === null || all.length === 0) {
        return false;
    }
    const { last } = viewPages(first, all.length, chosen.size);
    if (page < first || page > last || aheadCovers(page, top)) {
        showView(page, top - READING_LINE_PX);
        return true;
    }
    const lowest = Math.max(0, document.documentElement.scrollHeight - window.innerHeight);
    const target = Math.min(Math.max(0, top - READING_LINE_PX), lowest);
    const seen = top - window.scrollY >= READING_LINE_PX - 16 && (share < 1 ? top : bottom) - window.scrollY <= roomInView() * share;
    if (!seen && Math.abs(target - window.scrollY) > 1) {
        window.scrollTo({ top: target, behavior: "smooth" });
    }
    return true;
}

/** Whether a place on `page` at `x`, `top` in the document's pixels is out of sight across the row: beside the view, or under the next page's top half. */
export function besideView(x: number, page: number, top: number): boolean {
    return turningPages() && (x < window.scrollX || x > window.scrollX + window.innerWidth || aheadCovers(page, top));
}

/**
 * A tap within a finger's width (`--h-touch`) of the screen's left or right edge turns back or forward, at the chosen
 * size; true when it did, so the tap goes no further.
 */
export function edgeTapped(event: MouseEvent): boolean {
    if (!turningPages() || zoomed()) {
        return false;
    }
    const by = edgeTurn(event.clientX, window.innerWidth, parseFloat(token("h-touch")) || 0);
    if (by === 0) {
        return false;
    }
    turn({ by });
    return true;
}

/** After a new layout (a turn of the iPad, Split View): the view shown stays in view, whole (E-score-23). */
export function keepView(): void {
    if (turningPages()) {
        showView(first, window.scrollY);
    }
}

/**
 * Listens to the pinch and the scroll: zoomed in, the row may be moved every way (`data-zoomed`); back at the chosen
 * size, or moved off a view by anything else, the nearest view comes back whole once the row stands still.
 */
export function listenTurning(): void {
    let settling = 0;
    const settle = (): void => {
        window.clearTimeout(settling);
        settling = window.setTimeout(() => {
            const all = pages();
            if (!turningPages() || zoomed() || chosen === null || all.length === 0) {
                return;
            }
            const size = chosen.size;
            const count = viewStart(all.length, all.length, size);
            const centres = Array.from({ length: count }, (_, index) => {
                const { first: start, last } = viewPages(index + 1, all.length, size);
                return (all[start - 1].getBoundingClientRect().left + all[last - 1].getBoundingClientRect().right) / 2;
            });
            // Back on the view shown, the next page's top half over it stays.
            const nearest = nearestView(centres, window.innerWidth / 2);
            if (nearest === first) {
                placeView(nearest, window.scrollY);
            } else {
                showView(nearest, window.scrollY);
            }
        }, parseFloat(token("t-base")) || 0);
    };
    window.visualViewport?.addEventListener("resize", () => {
        document.body.toggleAttribute("data-zoomed", zoomed());
        settle();
    });
    window.addEventListener("scroll", () => {
        if (turningPages() && !zoomed()) {
            settle();
        }
    }, { passive: true });
}
