// Whose a short tap on the iPad's score page is (../sheet-taps.ts, the kit's zones PS-15), asked with what lies on the page
// now: the kit's sizes, the view, the chosen place as its band is drawn and the cursor.
import { token } from "../../layout/tokens.js";
import { bandBoxes } from "../selection-boxes.js";
import { edgeRings } from "../selection-place-draw.js";
import { type SheetNow, type TapOwner, type TapZones, tapOwner } from "../sheet-taps.js";
import type { PagePoint } from "../page-contract.js";
import { state } from "./page-state.js";

function zones(): TapZones {
    const size = (name: string): number => Number.parseFloat(token(`polka-size-${name}`)) || 0;
    return { paper: size("paper-margin"), edge: size("hit-place-edge"), cursor: size("hit-cursor"), staff: size("hit-staff"), head: size("hit-notehead") };
}

/** Whose a tap at a point of the document is; `cursor` where the cursor is drawn, for one who asks about a tap on it too. */
export function sheetOwner({ x, y }: PagePoint, cursor: SheetNow["cursor"] = null): TapOwner {
    if (state.geometry === null) {
        return "neither";
    }
    const place = bandBoxes(document.body);
    const left = -document.body.getBoundingClientRect().left;
    const view = { left, right: left + document.documentElement.clientWidth };
    return tapOwner(state.geometry, { view, place, rings: edgeRings(document.body, place).rings, cursor }, zones(), x, y);
}
