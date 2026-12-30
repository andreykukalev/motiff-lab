// «Счёт над нотами» (brief 4.4.14; canvas B-43): the count of the place written over its top staff, each beat's number
// and, where the place divides the beat, the syllables between. It is the app's layer, never part of the engraving: marks
// laid over the pages (Web/score.css `.count-mark`), as large as the notes ask for (page-help-type.ts), placed again whenever the pages are laid out and
// engraving nothing. music-core counts (`rhythm.count`: where each mark stands and what it says); this only puts each at
// its tick over the system that holds it. Hidden while sight-reading (score.css) and in focus, as the place's other marks,
// and while notes are hidden (brief 4.9.1: with the notes goes all that is tied to them; page-closed.ts says when).
import { overlayMark } from "../playheads.js";
import type { PageCommands } from "../page-contract.js";
import type { PageCountMark } from "../page-tool-marks.js";
import { betweenSize, helpSize } from "./page-help-type.js";
import { placeMarks } from "./page-head-marks.js";
import { state } from "./page-state.js";

const COUNT_CLASS = "count-mark";

let shown: PageCountMark[] = [];
/** Notes are hidden now (page-closed.ts `closed`): the count is put away until they show. */
let away = false;

/** The count to show: each mark { at, text, kind } in the piece's ticks; none takes it away. Answers how many it placed. */
export function count({ marks }: Parameters<PageCommands["count"]>[0]): number {
    const had = shown;
    shown = marks ?? [];
    const placed = placeCount();
    if (had.length + shown.length > 0) {
        placeMarks(); // the names at the notes keep clear of the count
    }
    return placed;
}

/** Notes were hidden (`on`) or all show again: the count goes with them and comes back. Places or removes the marks. */
export function putCountAway(on: boolean): void {
    if (away !== on) {
        away = on;
        placeCount();
    }
}

/** Puts the count's marks where their ticks are on the pages now; none in focus or while notes are hidden. */
export function placeCount(): number {
    for (const old of document.querySelectorAll(`body > .${COUNT_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    const timeline = state.timeline;
    if (geometry === null || timeline === null || state.focus || away) {
        return 0;
    }
    let placed = 0;
    for (const mark of shown) {
        const at = geometry.playhead(mark.at, (id) => timeline.onsetOf(id));
        if (at === undefined) {
            continue;
        }
        const element = overlayMark(COUNT_CLASS);
        element.textContent = mark.text;
        element.dataset.kind = mark.kind;
        const space = at.bar.staves[0]?.space ?? 0;
        element.style.fontSize = `${mark.kind === "beat" ? helpSize(space) : betweenSize(space)}px`;
        element.style.left = `${at.x}px`;
        element.style.top = `${at.top}px`;
        element.hidden = false;
        document.body.append(element);
        placed += 1;
    }
    return placed;
}
