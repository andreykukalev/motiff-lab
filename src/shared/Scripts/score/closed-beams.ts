// A beam over a stretch that closes only some of its notes (closed-notes.ts, E-closed-2): nothing of it stays over the
// closed ones, whose rhythm it would tell, and each open note keeps its stem with a short end of every beam it had, so it
// still reads as long as it is written. The beam's bars are cut halfway between an open stem and the closed one next to it.
// A bar is Verovio's `polygon` of the beam's `g.beam`, its ends upright, in the coordinates its stems have; what it was
// before the cut stays with it (`WHOLE`), so the next stretch, or none, starts from the whole beam.
import type { EngravedElement } from "./closed-notes.js";
import { num, numbers } from "./svg-parse.js";

/** Keeps a cut bar's own points. */
const WHOLE = "data-whole";

/** From where to where across a beam's open notes keep it, and their stems. */
interface Span {
    from: number;
    to: number;
    stems: number[];
}

interface Point {
    x: number;
    y: number;
}

/** Cuts a bar of a beam to its notes that stay open, or makes it whole again. False when none of it is over an open note. */
export function cutBar(bar: EngravedElement, open: readonly Span[]): boolean {
    const whole = bar.getAttribute(WHOLE) ?? bar.getAttribute("points") ?? "";
    const pieces = piecesOf(whole, open);
    const cut = pieces.join(" ");
    if (cut === whole || pieces.length === 0) {
        bar.setAttribute("points", whole);
        bar.removeAttribute(WHOLE);
    } else {
        bar.setAttribute(WHOLE, whole);
        bar.setAttribute("points", cut);
    }
    return pieces.length > 0;
}

/** Where a beam's open notes keep it: from halfway to the closed stem before each run of them to halfway to the one after. */
export function openSpans(stems: readonly { x: number; hidden: boolean }[]): Span[] {
    const inOrder = [...stems].sort((a, b) => a.x - b.x);
    const spans: Span[] = [];
    inOrder.forEach((stem, index) => {
        const before = inOrder[index - 1];
        if (stem.hidden) {
            return;
        }
        if (before === undefined || before.hidden) {
            spans.push({ from: before === undefined ? -Infinity : (before.x + stem.x) / 2, to: Infinity, stems: [] });
        }
        spans[spans.length - 1].stems.push(stem.x);
        const after = inOrder[index + 1];
        if (after?.hidden === true) {
            spans[spans.length - 1].to = (stem.x + after.x) / 2;
        }
    });
    return spans;
}

/**
 * The points of a bar's pieces over the open spans, `whole` itself where one span holds it all. A piece no open stem
 * stands on is a closed note's own short bar reaching past the middle, and goes with it. Several are drawn as one polygon:
 * the lines that join them go there and back, so they fill nothing.
 */
function piecesOf(whole: string, open: readonly Span[]): string[] {
    const points = pointsOf(whole);
    const xs = points.map((point) => point.x);
    const [left, right] = [Math.min(...xs), Math.max(...xs)];
    if (open.some((span) => span.from <= left && span.to >= right)) {
        return [whole];
    }
    // The bar's two long edges, each from left to right: Verovio writes the corners round the bar.
    const ends = (x: number): number[] => points.filter((point) => point.x === x).map((point) => point.y).sort((a, b) => a - b);
    const [atLeft, atRight] = [ends(left), ends(right)];
    const at = (edge: number, x: number): string =>
        `${num(x)},${num(atLeft[edge] + (atRight[edge] - atLeft[edge]) * ((x - left) / (right - left)))}`;
    const corners = open
        .map((span) => ({ from: Math.max(span.from, left), to: Math.min(span.to, right), stems: span.stems }))
        .filter(({ from, to, stems }) => stems.some((x) => x >= from && x <= to))
        .map(({ from, to }) => [at(0, from), at(0, to), at(1, to), at(1, from), at(0, from)].join(" "));
    return corners.length > 1 ? [...corners, corners[0].split(" ")[0]] : corners;
}

function pointsOf(text: string): Point[] {
    const values = numbers(text);
    return Array.from({ length: Math.floor(values.length / 2) }, (_, index) => ({ x: values[2 * index], y: values[2 * index + 1] }));
}
