// «Сыграл иначе» on the iPad's score page (2.0 stage 3, brief 4.9.4 and 6.8.8): while the notes of a place are open
// after a try, each of its bars has a pencil mark under it that the musician sets and takes off by a touch; the app
// marks nothing itself. Swift's ClosedNotes owns which bars are marked and sends them (`differs`); the page draws a
// button under each bar's ink, again whenever the pages are laid out, and names the bar touched (`differBar`). Never in focus, never in sight-reading (score.css).
import type { PageCommands } from "../page-contract.js";
import type { PageDifferBar } from "../page-tool-marks.js";
import { post, state } from "./page-state.js";

/** The class of a bar's mark (score.css; a press on it is no place of the selection, selection-place-layer.ts). */
export const DIFFER_CLASS = "differ-mark";

/** The bars Swift sent last, and the word a marked one shows («иначе»). */
let shown: { bars: PageDifferBar[]; word: string } = { bars: [], word: "" };

/** The bars of the open place with which are marked, or none; answers how many marks are drawn. */
export function differs({ bars, word }: Parameters<PageCommands["differs"]>[0]): number {
    shown = { bars: bars ?? [], word: word ?? "" };
    return drawDiffers();
}

/** Draws the marks where their bars are now: each under the middle of its bar, below all the bar's ink. */
export function drawDiffers(): number {
    for (const old of document.querySelectorAll(`body > .${DIFFER_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null || state.focus) {
        return 0;
    }
    let drawn = 0;
    for (const bar of shown.bars) {
        const place = geometry.barAt(bar.tick);
        if (place === undefined) {
            continue;
        }
        const mark = document.createElement("button");
        mark.type = "button";
        mark.className = bar.on ? `${DIFFER_CLASS} on` : DIFFER_CLASS;
        mark.dataset.bar = String(bar.bar);
        mark.setAttribute("aria-label", bar.label);
        mark.setAttribute("aria-pressed", String(bar.on));
        mark.textContent = bar.on ? shown.word : "";
        mark.style.left = `${(place.left + place.right) / 2}px`;
        mark.style.top = `${Math.max(place.bottom, place.ink.bottom)}px`;
        document.body.append(mark);
        drawn += 1;
    }
    return drawn;
}

/** A tap on a bar's mark names the bar to Swift, which sets the mark or takes it off; false for a tap on anything else. */
export function tapOnDiffer(target: Element | null): boolean {
    const mark = target?.closest<HTMLElement>(`.${DIFFER_CLASS}`);
    if (mark === null || mark === undefined) {
        return false;
    }
    post({ differBar: Number(mark.dataset.bar) });
    return true;
}
