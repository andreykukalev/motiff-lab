// The row of pages that turn (page-turning.ts) coming to rest on a view: once it stands still, with no finger on it and no stroke
// being written, the nearest view is brought exactly into the room, and is the one shown if the player moved the row.
import { nearestView, restingView, viewPages, viewStart } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { hideAheadScrolledAway } from "./page-ahead.js";
import { turnedByHand } from "./page-following.js";
import { keepView, placedInRoom, placeWithin, showView, turningPages, viewAtSize, zoomed } from "./page-turning.js";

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

/** Whether a stroke of the pen is being written. */
export function writingNow(): boolean {
    return writingOn;
}

/** The row comes to rest at once when its timer (`settleSoon`) still runs or the frame after it is waited for; nothing when neither. */
export function restNow(): void {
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
    const view = viewAtSize();
    if (view === null || state.touching || writingOn) {
        return;
    }
    // The room's width changed since the view was placed (the iPad turning, its pages laid out again): the scroll that
    // brought this is the new layout's, not a turn; the view shown stays (walk run 49710589325: page 2 became 1).
    if (!placedInRoom()) {
        keepView();
        return;
    }
    const { first, size } = view;
    const all = [...document.querySelectorAll<HTMLElement>("#pages > .page")];
    const count = viewStart(all.length, all.length, size);
    const centres = Array.from({ length: count }, (_, index) => {
        const { first: start, last } = viewPages(index + 1, all.length, size);
        return (all[start - 1].getBoundingClientRect().left + all[last - 1].getBoundingClientRect().right) / 2;
    });
    const rest = restingView(nearestView(centres, window.innerWidth / 2), first, touched);
    touched = false;
    if (rest === first) {
        placeWithin(window.scrollY);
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
