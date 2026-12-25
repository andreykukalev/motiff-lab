// The pen's colour bars (finding 31, v0.10 d-5; only the iPad uses it): the tool colours the score exactly as Select
// selects it, by the same place rule (selection-place-layer.ts with no selection, so every press is a new passage): a drag
// draws the dashed rectangle and colours what it covers on the selection's grid (selection-grid.ts, a tuplet one block),
// a tap on a bar colours the bar and a tap on a note head the beats round the note, as Select picks it. What it colours
// goes to Swift, which keeps it as music-core's highlights; nothing here changes the selection. Pure; nothing here touches the DOM.

import type { TickRange } from "../selection/selection-gesture.js";
import { drawnRange } from "../selection/selection-places.js";

/**
 * What a tap on a note head colours: the beats round the note, from the line at or before its onset to the line at or
 * after its end (`lines`, the beat lines with the barlines), as Select's tap on a note takes the beats round it.
 */
export function noteUnit(onset: number, end: number, lines: readonly number[]): TickRange | undefined {
    return drawnRange(onset, Math.max(onset, end), lines);
}
