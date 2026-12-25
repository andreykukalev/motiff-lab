// Whose a short tap on the iPad's score page is (../sheet-taps.ts, the kit's zones PS-15), asked with what lies on the page
// now: the kit's sizes, the view, the chosen place as its band is drawn and the cursor.
import { token } from "../../layout/tokens.js";
import { bandBoxes } from "../selection-boxes.js";
import { edgeRings } from "../selection-place-draw.js";
import { ShortPress, tapSlop } from "../short-press.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { type SheetNow, type TapOwner, type TapZones, tapOwner } from "../sheet-taps.js";
import type { PagePoint } from "../page-contract.js";
import { post, state } from "./page-state.js";

/** Whether the last press was a short tap of one finger, which the empty paper alone answers; it follows the page's pointers (page-taps.ts). */
export const shortPress = new ShortPress(tapSlop);

/** Temporary: what the page heard, in its title, which the walk's probe reads. */
export function diary(what: string): void {
    document.title = `${document.title}|${what}`.slice(-1500);
}

function zones(): TapZones {
    const size = (name: string): number => Number.parseFloat(token(`polka-size-${name}`)) || 0;
    return { paper: size("paper-margin"), edge: size("hit-place-edge"), cursor: size("hit-cursor"), staff: size("hit-staff"), head: size("hit-notehead") };
}

/** Whose a tap at a point of `sheet` is, by the kit's zones: the pages' or «Крупно»'s card, each in its own pixels. */
export function ownerOn(geometry: ScoreGeometry, sheet: SheetNow, { x, y }: PagePoint): TapOwner {
    return tapOwner(geometry, sheet, zones(), x, y);
}

/** Whose a tap at a point of the document is; `cursor` where the cursor is drawn, for one who asks about a tap on it too. */
export function sheetOwner(point: PagePoint, cursor: SheetNow["cursor"] = null): TapOwner {
    if (state.geometry === null) {
        return "neither";
    }
    const place = bandBoxes(document.body);
    const left = -document.body.getBoundingClientRect().left;
    const view = { left, right: left + document.documentElement.clientWidth };
    return ownerOn(state.geometry, { view, place, rings: edgeRings(document.body, place).rings, cursor }, point);
}

/** Tells Swift of a short tap on the empty paper (`blank`), which hides the panels or brings them back; false where it is none. */
export function paperTap(owner: TapOwner): boolean {
    diary(`TAP:${owner}:${shortPress.wasTap()}`);
    if (owner !== "paper" || !shortPress.wasTap()) {
        return false;
    }
    post({ blank: true });
    return true;
}
