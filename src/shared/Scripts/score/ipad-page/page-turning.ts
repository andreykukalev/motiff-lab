// «По страницам» on the iPad's score page (decision record 0036 section 3, the spec score-reading section 4; rules in
// ../page-turn.ts): the pages stand in one row (score.css, `data-turning`), each view, a page or two side by side, exactly
// in the room and the next out of sight beside it, so a turn only scrolls the row to the next view at once: nothing is
// laid out again, however long the piece (the spec's check 8). The view shown is this module's; Swift turns it
// (`turn`, from a swipe, a key, a pedal or VoiceOver) and a tap within a finger's width of the screen's edge turns it here.
// While the player has zoomed in, the row is free to look round; at the chosen size it comes back to the nearest view.
import { edgeTurn, nearestView, pageViewOf, turnedTo, type PageView, viewPages, viewStart, withinView } from "../page-turn.js";
import type { PageCommands } from "../page-contract.js";
import { token } from "../../layout/tokens.js";
import { inView, layout, roomInView } from "./page-layout.js";
import { showPage } from "./page-navigation.js";

/** What Swift chose; null while it has said nothing, which is the continuous document as before. */
let chosen: PageView | null = null;
/** The first page of the view shown, from 1. */
let first = 1;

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
 * at `top`, at once; false in «Лентой» or with no pages.
 */
export function showView(page: number, top = 0): boolean {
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
    const end = document.documentElement.scrollHeight - window.innerHeight;
    // A view taller than the room scrolls by what shows above the roll's drawer, when it is open.
    const step = withinView(window.scrollY, roomInView(), end, Number(by) || 0);
    const next = turnedTo(first, step.turn, all.length, chosen.size);
    if (step.turn !== 0 && next === first) {
        return false;
    }
    const before = { x: window.scrollX, y: window.scrollY };
    showView(next, step.top);
    return window.scrollX !== before.x || window.scrollY !== before.y;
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

/** After a new layout (a turn of the iPad, Split View): the view shown stays in view. */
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
            showView(nearestView(centres, window.innerWidth / 2), window.scrollY);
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
