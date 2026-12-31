// What the stylus leads where it writes (behavior.md, 4.11.9; canvas ST-05, ST-08, ST-10, NE-16): its touches are the app's (InkInput), which
// asks here whether an edge of the place or a label's word is under it and then says where it goes (`lead`). The edge is moved
// by the place layer as a finger moves it, the word by page-label-carry.ts; the bars it fills are page-colouring.ts's; a new place («Место» of its
// palette) is the place layer's too, drawn from anywhere, a tap the one bar.
import type { PageCommands } from "../page-contract.js";
import { fillBars } from "./page-colouring.js";
import { dropLabel, leadLabel, placeOf, putBack, takeLabel } from "./page-label-carry.js";
import { places } from "./page-selection.js";
import { windowShift } from "./page-state.js";
import { labelUnder, pressSign } from "./page-stylus.js";

/** A step of what the stylus leads, at a point of the document. Whether it has something: at `down` nothing may be there. */
export function lead({ what, step, x, y, colour = "none" }: Parameters<PageCommands["lead"]>[0]): boolean {
    const by = windowShift();
    const at = { x: x + by.x, y: y + by.y };
    if (what === "edge" || what === "place") {
        return places.lead(step, { clientX: at.x, clientY: at.y }, what === "place");
    }
    if (what === "fill") {
        return fillBars(step, at, colour);
    }
    if (step === "down") {
        const mark = labelUnder({ x, y });
        if (mark !== null) {
            takeLabel(placeOf(mark), at);
        }
        return mark !== null;
    }
    if (step === "move") {
        leadLabel(at);
    } else if (step === "cancel") {
        putBack();
    } else if (dropLabel() === "pressed") {
        // Held and let go where it was: a press of the sign, as a finger's.
        pressSign({ x, y });
    }
    return true;
}
