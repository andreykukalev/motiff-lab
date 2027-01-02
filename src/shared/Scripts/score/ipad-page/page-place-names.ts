// The names the musician gave to places that are no own phrase, on the iPad's score page (kit rules, «Имя места»; canvas F-18, F-25;
// #1433): by hand over the top staff at the place's start, with no number and no comma; over a label of the bar, the nearest to the
// notes, and under a phrase's number. A touch of one chooses its whole place (page-taps.ts posts `placeMark`). The names are what the
// app told last (page-phrase-state.ts); page-phrases.ts draws them among the other signs.
import type { SignAnchor } from "../phrase-signs.js";
import { type Made, cutTo, moveTo, sign } from "./page-phrase-elements.js";
import { pageOf, startAnchor } from "./page-phrase-places.js";
import { shownPlaces } from "./page-phrase-state.js";
import { type SignDrawing, type SignTarget, pressOver, standOver } from "./page-sign-drawing.js";

/**
 * The names, each to be placed before the numbers, which stand over it. One longer than its room, to the next sign on its system or
 * the system's end (`ends`), is cut there (a letter of a phrase that is chosen stands over it instead, so that a choice changes no name), but keeps a touch target's width: the sign it then reaches stands over it.
 */
export function makePlaceNames(drawing: SignDrawing, ends: (start: SignAnchor) => number, targets: SignTarget[]): Made[] {
    return shownPlaces().names.flatMap((place) => {
        const start = startAnchor(drawing.geometry, place.onset);
        if (start === null) {
            return [];
        }
        // The name of a place that starts at the paper's very edge stands a little before it, never off the paper.
        const last = (pageOf(start.bar)?.right ?? Infinity) - drawing.measures.target - drawing.measures.numberRight;
        const at = { ...start, x: Math.min(start.x, last) };
        const name = sign("place", place.name);
        return [() => {
            const [whole, height] = [name.offsetWidth, name.offsetHeight];
            const room = ends(at) - at.x - drawing.measures.numberRight;
            const width = Math.min(whole, Math.max(room, drawing.measures.target));
            const placed = standOver(drawing, at, { number: width, letter: 0, name: 0, height, nameHeight: 0 });
            const rect = pressOver(drawing, at, placed, height, placed.number, width);
            drawing.under.push({ system: at.system, bar: at.bar, x: start.x, target: { ...rect } });
            targets.push({ rect, system: at.system, label: place.label, kind: "place-mark", data: { onset: place.onset, end: place.end } });
            return () => {
                moveTo(name, placed.number, placed.top);
                if (width < whole) {
                    cutTo(name, width);
                }
            };
        }];
    });
}
