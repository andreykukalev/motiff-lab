// Where the head of the sound's cursor stands over the staves (page-playheads.ts): at the line's end, and over a tempo printed
// there, which is read whole (#1387; the kit draws the head beside none). Reads the page only; score.css draws it.
import type { Rect } from "../page-reader.js";
import type { Playhead } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { boxesOf, printedOn, systemOf, tempoBoxes } from "./page-phrase-places.js";

/** How far over its place the head of the cursor at `at` goes, in pixels: 0 where it lies on no tempo, else clear of all that stands over it too. */
export function headRise(at: Playhead): number {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    const [half, high] = [measure("polka-measure-playhead-head-width") / 2, measure("polka-measure-playhead-head-height")];
    const foot = at.top - measure("polka-space-sm");
    const across = (box: Rect): boolean => box.right > at.x - half && box.left < at.x + half;
    if (!tempoBoxes(systemOf(at.bar)).some((box) => across(box) && box.top < at.top && box.bottom > foot - high)) {
        return 0;
    }
    const signs = boxesOf(document.querySelectorAll("body > :is(.phrase-sign, .label-sign, .try-plate)"));
    const clear = measure("polka-space-2xs");
    const up = [...printedOn(at.bar, new Map()), ...signs].filter(across).sort((one, other) => other.bottom - one.bottom)
        .reduce((lowest, box) => (box.top < lowest && box.bottom > lowest - high ? box.top - clear : lowest), foot);
    return foot - up;
}
