// The bar before the place while «Такт до места» sounds it (kit «Курсор звука, место и что звучит», 17.12, C-04): over its
// bar on each system it touches, hatched brass with a dashed `edge` border open toward the place (Web/score.css
// `.lead-bar`), its words under it («такт до места»); no handles, never part of the place. The app's session decides it
// (`PagePlayheads.lead`, what sounds before the place); this only draws it, again whenever the pages are laid out.
import { overlayMark } from "../playheads.js";
import { setBox } from "../selection-boxes.js";
import { state } from "./page-state.js";

const LEAD_CLASS = "lead-bar";
const LABEL_CLASS = "lead-bar-label";

/** Draws the bar before the place as the playback model last gave it, or takes it away; none in focus. */
export function drawLeadBar(): void {
    for (const old of document.querySelectorAll(`body > .${LEAD_CLASS}, body > .${LABEL_CLASS}`)) {
        old.remove();
    }
    const lead = state.heads?.lead ?? null;
    const geometry = state.geometry;
    if (lead === null || geometry === null || state.focus) {
        return;
    }
    // Open on its right toward the place also when the place goes on on the next system (E-pagecursor-4).
    const runs = geometry.band(lead.start, lead.end);
    for (const run of runs) {
        const bar = overlayMark(LEAD_CLASS);
        setBox(bar, run);
        put(bar);
    }
    const first = runs[0];
    if (first !== undefined && lead.label !== "") {
        const label = overlayMark(LABEL_CLASS);
        label.textContent = lead.label;
        label.style.left = `${first.left}px`;
        label.style.top = `${first.bottom}px`;
        put(label);
    }
}

/** A mark placed, shown on the page. */
function put(element: HTMLElement): void {
    element.hidden = false;
    document.body.append(element);
}
