// A place just gone to is marked for a moment (behavior.md, part 10, «Переход к другому месту»), so that the eye finds it on the
// sheet that came: its bar, in the fill of a chosen place, which fades once the sheet stands. A chosen place has that fill already (E-motion-3, E-motion-4).
import { overlayMark } from "../playheads.js";
import { setBox } from "../selection-boxes.js";
import { motionOf } from "./page-motion.js";
import { chosenPlace } from "./page-selection.js";
import { state } from "./page-state.js";

/** The mark, fading; null for none. */
let fading: { mark: HTMLElement; fades: Animation } | null = null;

/** The bar that holds `tick` is marked for a moment. */
export function markGoneTo(tick: number): void {
    forgetGoneTo();
    const bar = state.geometry?.barAt(tick);
    const place = chosenPlace();
    if (bar === undefined || (place !== null && bar.end > place.start && bar.tick < place.end)) {
        return;
    }
    const mark = overlayMark("gone-to");
    setBox(mark, bar);
    mark.hidden = false;
    document.body.append(mark);
    const fades = mark.animate([{ opacity: 1 }, { opacity: 0 }], { ...motionOf("reflow"), delay: motionOf("panel").duration, fill: "both" });
    fades.onfinish = forgetGoneTo;
    fading = { mark, fades };
}

/** The mark goes, before the pages are laid out elsewhere too. */
export function forgetGoneTo(): void {
    // A mark taken off would still end, and take the next one with it.
    fading?.fades.cancel();
    fading?.mark.remove();
    fading = null;
}
