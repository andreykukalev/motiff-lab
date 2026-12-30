// One drawing of the signs by hand over the systems of the iPad's score page: what it reads of the page once, the labels already
// placed, which the phrases' numbers and the bookmarks' flags stand over (canvas F-25), and where each sign stands, from which the
// systems' room is measured (page-sign-room.ts). Places signs; draws nothing.
import type { Rect } from "../page-reader.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import type { SignOver } from "../sign-room.js";
import { type PlacedSign, type SignAnchor, type SignInk, type SignSizes, placeSign, targetOver } from "../phrase-signs.js";
import { engravedOn } from "./page-phrase-places.js";

/** A label's sign placed over its system, with its touch target. */
export interface LabelOver extends SignOver {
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

export interface SignDrawing {
    geometry: ScoreGeometry;
    measures: SignSizes;
    /** What is engraved on each system, read once (`engravedOn`). */
    seen: Map<number, Rect[]>;
    /** What the next signs stand over: the labels, then the names of places (page-place-names.ts adds each it places). */
    under: { system: number; target: Rect }[];
    /** Where the signs placed so far stand. */
    signs: SignOver[];
}

/** Places a sign over its system, clear of what is printed there and over the labels and the names it would lie on, its name no further than `end`. */
export function standOver({ measures, seen, under: below, signs }: SignDrawing, at: SignAnchor & { bar: ScoreBar }, ink: SignInk, end = at.limit): PlacedSign {
    const under = below.filter((sign) => sign.system === at.system).map((sign) => sign.target);
    const placed = placeSign(at, ink, engravedOn(at.bar, seen), measures, end, under);
    signs.push({ system: at.system, box: { left: placed.number, right: placed.right, top: placed.top, bottom: placed.top + ink.height } });
    return placed;
}

/**
 * The touch target of a word of a placed sign, `width` wide at `left`: it starts at the sign's top at the kit's height, and ends at
 * its foot where the sign stands over a label or a name, whose own target is under it.
 */
export function pressOver({ measures }: SignDrawing, at: SignAnchor, { top }: PlacedSign, height: number, left: number, width: number): Rect {
    const lifted = top < at.staffTop - measures.numberAbove;
    return targetOver(left, width, lifted ? top + height - measures.target / 2 : top + measures.target / 2, measures.target);
}
