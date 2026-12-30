// Whose a short tap on the iPad's score page is (../sheet-taps.ts, the kit's zones PS-15), asked with what lies on the page
// now: the kit's sizes, the view, the chosen place as its band is drawn and the cursor.
import { token } from "../../layout/tokens.js";
import { bandBoxes } from "../selection-boxes.js";
import { edgeRings } from "../selection-place-draw.js";
import { ShortPress, tapSlop } from "../short-press.js";
import { type SheetNow, type TapOwner, type TapZones, tapOwner } from "../sheet-taps.js";
import type { PagePoint } from "../page-contract.js";
import { post, state } from "./page-state.js";

/** Whether the last press was a short tap of one finger, which the empty paper alone answers; it follows the page's pointers (page-taps.ts). */
export const shortPress = new ShortPress(tapSlop);

function zones(): TapZones {
    const size = (name: string): number => Number.parseFloat(token(`polka-size-${name}`)) || 0;
    return { paper: size("paper-margin"), edge: size("hit-place-edge"), cursor: size("hit-cursor"), staff: size("hit-staff"), head: size("hit-notehead") };
}

/** Whose a tap at a point of the document is, by the kit's zones; `cursor` where the cursor is drawn, for one who asks about a tap on it too. */
export function sheetOwner(point: PagePoint, cursor: SheetNow["cursor"] = null): TapOwner {
    if (state.geometry === null) {
        return "neither";
    }
    const place = bandBoxes(document.body);
    const left = -document.body.getBoundingClientRect().left;
    const view = { left, right: left + document.documentElement.clientWidth };
    return tapOwner(state.geometry, { view, place, rings: edgeRings(document.body, place).rings, cursor }, zones(), point.x, point.y);
}

/**
 * The part of the window the score shows, in window pixels: below the floating bar and above the pill (the body's padding,
 * score.css --pad-top and --pad-bottom, the bottom grown by a drawer's inset), where the place layer's autoscroll starts.
 */
export function scoreView(): { top: number; bottom: number } {
    const style = getComputedStyle(document.body);
    return { top: parseFloat(style.paddingTop) || 0, bottom: window.innerHeight - (parseFloat(style.paddingBottom) || 0) };
}

/** Tells Swift of a short tap on the empty paper (`blank`), which hides the panels or brings them back; false where it is none. */
export function paperTap(owner: TapOwner): boolean {
    if (owner !== "paper" || !shortPress.wasTap()) {
        return false;
    }
    post({ blank: true });
    return true;
}
