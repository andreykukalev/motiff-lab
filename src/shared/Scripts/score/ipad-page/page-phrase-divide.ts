// «Разделить здесь» on the iPad's score page (kit rules, «Части фразы»; canvas F-11; #1446): while the pencil's boundary tool is on
// and the sound's cursor stands inside one of the musician's phrases, a button beside the cursor's head and, dashed, the boundary it
// would set, at the cursor's note or the next one. The button stands over the staves, so that no note on them is under it. A touch of
// it is a tap of the tool there (page-phrase-tool.ts `phraseToolTap`). None while the cursor is held or the piece plays:
// page-playheads.ts says where it rests. Nothing here changes the phrases.
import { divideStop } from "../phrase-signs.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { moveTo } from "./page-phrase-elements.js";
import { onsetOf, startAnchor, systemBottom, systemRight } from "./page-phrase-places.js";
import { phraseToolOn, shown } from "./page-phrase-state.js";

/** Where the cursor rests; null while it is held, moves with the music or is not shown. */
let resting: number | null = null;

/** The cursor rests at `tick`, or does not (null): the button goes where it is. Told with each drawing of the cursor. */
export function cursorRests(tick: number | null): void {
    if (tick !== resting) {
        resting = tick;
        drawDivide();
    }
}

/** The button and the dashed line, drawn anew where the phrases, the tool and the cursor are now. */
export function drawDivide(): void {
    for (const old of document.querySelectorAll("body > .phrase-divide")) {
        old.remove();
    }
    const geometry = state.geometry;
    const cursor = resting === null ? undefined : geometry?.playhead(resting, onsetOf);
    if (!phraseToolOn() || geometry === null || resting === null || cursor === undefined) {
        return;
    }
    const from = resting;
    const at = divideStop(shown.phrases, (end) => geometry.barsIn(from, end).flatMap((bar) => geometry.onsets(bar, onsetOf)), from);
    const start = at === null ? null : startAnchor(geometry, at);
    if (at === null || start === null) {
        return;
    }
    const line = document.createElement("div");
    line.className = "phrase-divide line";
    line.setAttribute("aria-hidden", "true");
    moveTo(line, start.x, start.staffTop);
    line.style.height = `${systemBottom(start.bar) - start.staffTop}px`;
    const button = document.createElement("button");
    button.type = "button";
    button.className = "phrase-divide";
    button.textContent = shown.divideLabel;
    button.dataset.at = String(at);
    document.body.append(line, button);
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    const [aside, width] = [measure("polka-measure-divide-left"), button.offsetWidth];
    // Past the system's end there is no paper to stand on: it stands left of the cursor there.
    const left = cursor.x + aside + width <= systemRight(geometry, cursor.bar.system) ? cursor.x + aside : cursor.x - aside - width;
    moveTo(button, Math.max(left, 0), Math.max(cursor.top - button.offsetHeight - measure("polka-space-xs"), 0));
}
