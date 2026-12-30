// «При игре приложение листает само» on the iPad's score page (spec score-reading §4.1, v1.7 e-5; the rule is page-turn.ts
// `followed`): while the music plays in «По страницам» the view follows the playhead, the next page's top half over the
// page once the music is in its lower half (page-ahead.ts; at «По ширине» the lower half of the room on the page's last
// screen), the next view at once once it plays there. A turn by hand
// while it plays wins until the next «Играть» or a touch on the playhead or «к игре» (E-score-21, the lead's decision 30).
// The view shown and how it turns are page-turning.ts's; «Лентой» follows in page-sounding.ts, as before.
import { followed } from "../page-turn.js";
import type { Playhead } from "../score-geometry.js";
import { state } from "./page-state.js";
import { roomInView } from "./page-layout.js";
import { travel } from "./page-travel.js";
import { topFor } from "./page-whole-line.js";
import { aheadShown, hideAhead } from "./page-ahead.js";
import { aheadPart, showNextAhead, showPlace, showView, viewAtSize } from "./page-turning.js";

/** While the music plays, the system with the playhead keeps in the top third of a view taller than the room (spec §4.2). */
const FOLLOW_SHARE = 1 / 3;

/** Whether the player turned or scrolled by hand since the last «Играть», touch on the playhead or «к игре»: the view is theirs. */
let held = false;

/**
 * The view follows the playhead `at` (page-turn.ts `followed`); in a view taller than the room the system playing keeps
 * in its top third. Nothing in «Лентой», zoomed in (E-score-25), nor while the view is the player's. Answers the top
 * scrolled to, or null.
 */
export function followPlaying(at: Playhead | undefined): number | null {
    const view = viewAtSize();
    if (view === null || at === undefined || held) {
        return null;
    }
    const page = at.bar.page;
    const part = aheadPart(page);
    const lower = part !== null && at.top >= part.line;
    const shown = followed({ first: view.first, half: aheadShown() }, page, lower, view.count, view.size, part !== null && !loopReturns(page, part.line));
    const halfAhead = (): void => {
        if (shown.half && part !== null) {
            showNextAhead(part);
        }
    };
    const turns = shown.first !== view.first;
    if (turns || (aheadShown() && !shown.half)) {
        travel(() => {
            if (!shown.half) {
                hideAhead();
            }
            if (turns) {
                showView(shown.first, topFor(at, roomInView(), page));
                halfAhead();
            }
        });
    }
    if (!turns) {
        showPlace(page, at.top, at.bottom, FOLLOW_SHARE);
    }
    if (shown.half && !aheadShown()) {
        travel(halfAhead);
    }
    return window.scrollY;
}

/** Whether Цикл brings the music back to `page` above `line`: the next page's top half would come and go every round (E-score-24). */
function loopReturns(page: number, line: number): boolean {
    const loop = state.heads?.loop === true ? state.heads.selection : null;
    const start = loop ? state.geometry?.barAt(loop.start) : undefined;
    return start !== undefined && start.page === page && start.top < line;
}

/** A turn or a scroll by hand (a swipe, a key, a pedal, a tap on the next page's top half, the map of the piece): the view is the player's. */
export function turnedByHand(): void {
    held = true;
}

/** Whether the view is the player's now. */
export function handHolds(): boolean {
    return held;
}

/** After a new «Играть», a touch on the playhead or «к игре»: the view follows the music again at once. */
export function followTurnsAgain(): void {
    held = false;
}
