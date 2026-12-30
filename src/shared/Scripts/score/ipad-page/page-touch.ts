// A finger's touch that slipped, or was held, on the iPad's score page (kit «Полка», «Зоны касания и жесты»; IN-01). On the
// music stand a finger always slips a little, and from 10 pixels on iPadOS scrolls: the browser lets the pointer go and makes
// no click of it. Swift, which hears the whole of the finger's way (SheetTouch), says that it was a touch all the same
// (`touched`), and the page takes it as the click that never came: on a note, a mark or the paper. What a short
// tap's own click has done, or a gesture took (a hold that chose bars, an edge, the sound's line), is not done again.
import type { PageCommands } from "../page-contract.js";
import { colouring } from "./page-colouring.js";
import { carrySwallowsClick } from "./page-label-carry.js";
import { grabs, press } from "./page-playheads.js";
import { places } from "./page-selection.js";
import { shortPress } from "./page-sheet.js";
import { byKit, windowShift } from "./page-state.js";

/** The touch told while the page has not heard the finger lift yet. */
let waiting: Parameters<PageCommands["touched"]>[0] | null = null;

/** The click being made is the page's own. */
let making = false;

/** The finger touched the page at a point of the document. Acts once the page itself has heard it lift. */
export function touched(at: Parameters<PageCommands["touched"]>[0]): void {
    waiting = at;
    if (!shortPress.holding) {
        tap();
    }
}

/** Listens for the finger's lift, and for the click the browser sends of a touch that is none by itself: only `touched` says so. */
export function listenLateClicks(): void {
    document.addEventListener("pointerdown", () => {
        waiting = null;
    }, true);
    for (const name of ["pointerup", "pointercancel"]) {
        // After every listener of the lift, which may take the touch for a gesture's.
        document.addEventListener(name, () => {
            if (waiting !== null) {
                window.setTimeout(tap, 0);
            }
        }, true);
    }
    document.addEventListener("click", (event) => {
        if (!making && byKit("touch") && shortPress.lateClick()) {
            event.stopImmediatePropagation();
        }
    }, true);
}

/** The click of the touch told, where the finger came down; it is a second tap of a bar after one there. */
function tap(): void {
    const at = waiting;
    waiting = null;
    if (at === null || !byKit("touch") || shortPress.wasTap() || takenByGesture()) {
        return;
    }
    const by = windowShift();
    const point = { clientX: at.x + by.x, clientY: at.y + by.y };
    const target = document.elementFromPoint(point.clientX, point.clientY) ?? document.body;
    // A hold is no touch of the empty paper (sheet-taps.ts), slipped or not.
    if (!at.held) {
        shortPress.forgive();
    }
    making = true;
    places.tapped({ pointerId: 0, pointerType: "touch", isPrimary: true, button: 0, timeStamp: performance.now(), target, ...point });
    target.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, ...point }));
    making = false;
}

/** Whether a gesture of the page took the press, so that it is no tap; each is asked, as each forgets it then. */
function takenByGesture(): boolean {
    return [carrySwallowsClick(), ...[grabs, press, places, colouring].map((gesture) => gesture.swallowsClick())].includes(true);
}
