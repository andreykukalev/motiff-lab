// One drawing of the signs by hand over the systems of the iPad's score page: what it reads of the page once, the labels already
// placed, which the phrases' numbers and the bookmarks' flags stand over (canvas F-25), and where each sign stands, from which the
// systems' room is measured (page-sign-room.ts). Places signs; draws nothing.
import type { Rect } from "../page-reader.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import type { SignOver } from "../sign-room.js";
import { type PlacedSign, type SignAnchor, type SignInk, type SignSizes, placeSign, targetOver } from "../phrase-signs.js";
import { engravedOn } from "./page-phrase-places.js";

/** A label's sign placed over its system, over a `bar`, with its touch target. */
export interface LabelOver extends SignOver {
    bar: ScoreBar;
    target: Rect;
}

/** A sign's touch target: where it is, what a screen reader says of it, its class and what `page-taps.ts` reads of it. */
export interface SignTarget {
    rect: Rect;
    system: number;
    label: string;
    kind: "phrase-mark" | "place-mark";
    data: Record<string, number>;
}

/** What a sign stands over: a label of a `bar`, or the name of a place that starts at `x` there. */
interface Under {
    system: number;
    bar: ScoreBar;
    x?: number;
    target: Rect;
}

export interface SignDrawing {
    geometry: ScoreGeometry;
    measures: SignSizes;
    /** What is engraved on each system, read once (`engravedOn`). */
    seen: Map<number, Rect[]>;
    /** What the next signs stand over: the labels, then the names of places (page-place-names.ts adds each it places). */
    under: Under[];
    /** Where the signs placed so far stand. */
    signs: SignOver[];
}

/** The highest the labels of a sign's bar and the names that start where it does reach: it stands over them, wherever they are (E-sign-rows-1, E-placename-1). */
function footOver({ under }: SignDrawing, at: SignAnchor & { bar: ScoreBar }): number {
    return Math.min(...under.filter(({ bar, x }) => bar === at.bar && (x === undefined || x === at.x)).map(({ target }) => target.top));
}

/** Places a sign over its system, clear of what is printed there, over the labels of its bar and the labels and names it would lie on, its name no further than `end`. */
export function standOver(drawing: SignDrawing, at: SignAnchor & { bar: ScoreBar }, ink: SignInk, end = at.limit): PlacedSign {
    const { measures, seen, signs } = drawing;
    const under = drawing.under.filter((sign) => sign.system === at.system).map((sign) => sign.target);
    const placed = placeSign({ ...at, foot: footOver(drawing, at) }, ink, engravedOn(at.bar, seen), measures, end, under);
    signs.push({ system: at.system, box: { left: placed.number, right: placed.right, top: placed.top, bottom: placed.top + ink.height } });
    return placed;
}

/**
 * The touch target of a word of a placed sign, `width` wide at `left`: it starts at the sign's top at the kit's height, and ends at
 * its foot where the sign stands over a label or a name, whose own target is under it.
 */
export function pressOver(drawing: SignDrawing, at: SignAnchor & { bar: ScoreBar }, { top }: PlacedSign, height: number, left: number, width: number): Rect {
    const { measures } = drawing;
    const lifted = top < at.staffTop - measures.numberAbove || top + measures.target > footOver(drawing, at);
    return targetOver(left, width, lifted ? top + height - measures.target / 2 : top + measures.target / 2, measures.target);
}
