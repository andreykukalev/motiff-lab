// The flags of the bookmarks on the iPad's score page (kit rules, «Закладка в нотах»; canvas NT-02), signs in pencil that
// take no tap: one that starts where a phrase's number or a part's letter stands goes with that sign (page-phrases.ts
// places it there), any other stands alone at its place's start, where a number would. One flag for all the bookmarks
// that start together. Where they start is what the app told last (page-phrase-state.ts).
import { type Made, moveTo, sign } from "./page-phrase-elements.js";
import { startAnchor } from "./page-phrase-places.js";
import { shownPlaces } from "./page-phrase-state.js";
import { type SignDrawing, standOver } from "./page-sign-drawing.js";

/** The flag of the bookmarks that start at `tick`, on the page and not yet in its place; null with none. */
export function flagOf(tick: number): HTMLElement | null {
    return shownPlaces().flags.has(tick) ? sign("flag", "") : null;
}

/** Puts a flag `high` with its middle on the line of the sign it stands by. */
export function putFlag(flag: HTMLElement | null, left: number | null, middle: number, high: number): void {
    if (flag !== null && left !== null) {
        moveTo(flag, left, middle - high / 2);
    }
}

/** The flags that stand alone: those of the ticks where no number and no letter stands (`signed`). */
export function makeFlags(drawing: SignDrawing, signed: ReadonlySet<number>): Made[] {
    return [...shownPlaces().flags].filter((tick) => !signed.has(tick)).flatMap((tick) => {
        const at = startAnchor(drawing.geometry, tick);
        const flag = at === null ? null : flagOf(tick);
        if (at === null || flag === null) {
            return [];
        }
        return [() => {
            const placed = standOver(drawing, at, { number: flag.offsetWidth, letter: 0, name: 0, height: flag.offsetHeight, nameHeight: 0 });
            return () => moveTo(flag, placed.number, placed.top);
        }];
    });
}
