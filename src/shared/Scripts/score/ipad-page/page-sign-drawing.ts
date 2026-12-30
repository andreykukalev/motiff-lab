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

export interface SignDrawing {
    geometry: ScoreGeometry;
    measures: SignSizes;
    /** What is engraved on each system, read once (`engravedOn`). */
    seen: Map<number, Rect[]>;
    labels: readonly LabelOver[];
    /** Where the signs placed so far stand. */
    signs: SignOver[];
}

/** The highest the labels over a bar reach: its number, letters and flags stand over them (E-sign-rows-1). */
function footOver({ labels }: SignDrawing, bar: ScoreBar): number {
    return Math.min(...labels.filter((label) => label.bar === bar).map((label) => label.target.top));
}

/** Places a sign over its system, clear of what is printed there, over the labels of its bar and those it would lie on, its name no further than `end`. */
export function standOver(drawing: SignDrawing, at: SignAnchor & { bar: ScoreBar }, ink: SignInk, end = at.limit): PlacedSign {
    const { measures, seen, labels, signs } = drawing;
    const under = labels.filter((label) => label.system === at.system).map((label) => label.target);
    const placed = placeSign({ ...at, foot: footOver(drawing, at.bar) }, ink, engravedOn(at.bar, seen), measures, end, under);
    signs.push({ system: at.system, box: { left: placed.number, right: placed.right, top: placed.top, bottom: placed.top + ink.height } });
    return placed;
}

/**
 * The touch target of a word of a placed sign, `width` wide at `left`: it starts at the sign's top at the kit's height, and ends at
 * its foot where the sign stands over a label, whose own target is under it.
 */
export function pressOver(drawing: SignDrawing, at: SignAnchor & { bar: ScoreBar }, { top }: PlacedSign, height: number, left: number, width: number): Rect {
    const { measures } = drawing;
    const lifted = top < at.staffTop - measures.numberAbove || top + measures.target > footOver(drawing, at.bar);
    return targetOver(left, width, lifted ? top + height - measures.target / 2 : top + measures.target / 2, measures.target);
}
