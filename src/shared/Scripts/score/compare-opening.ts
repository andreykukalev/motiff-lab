// The clef and the key in force written again where the notes of two compared places go on after a tile of folded bars
// (compare-sheet.ts; canvas F-21), as an engraver begins a line: after bars not seen nobody could tell them.
import type { Strip } from "./draft-strip.js";

/** What a row's staves begin with again in one bar: the signs of each staff and how far they are moved to stand before it. */
export interface Opening {
    /** How much room it takes, in the engraving's pixels. */
    width: number;
    signs: { sign: SVGUseElement; by: number }[];
}

/** The room before, between and after the signs, in pixels of the engraving. */
const ROOM = 6;
/** The natural sign: a key that ends says no more. */
const NATURAL = "E261";
/** The font's own signs of a clef that changes within the notes, two thirds of the clef that begins a line (SMuFL). */
const CHANGED = /#E07[A-C]/;
const CHANGED_BY = 1.5;

/** What the row `row` begins with again in the bar `bar` of an engraving that stands in the page; `left` is where that bar begins. */
export function openingOf(measures: SVGGraphicsElement[], row: number, bar: number, left: number): Opening {
    const staves = (measure: Element): Element[] => [...measure.querySelectorAll(`:scope > g.staff[id^="r${row}_"]`)];
    const before = measures.slice(0, bar).map(staves);
    const origin = measures[0]!.ownerSVGElement!.closest("svg:not(.definition-scale)")!.getBoundingClientRect().left;
    const rows = staves(measures[bar]!).map((_, staff) => {
        const all = (name: string): Element[] => before.flatMap((each) => [...(each[staff]?.querySelectorAll(`g.${name}`) ?? [])]);
        const clef = all("clef").at(-1)?.querySelector<SVGUseElement>("use") ?? null;
        const key = [...all("keySig").at(-1)?.querySelectorAll<SVGUseElement>("use") ?? []].filter((sign) => !(sign.getAttribute("xlink:href") ?? "").includes(NATURAL));
        const placed: { sign: SVGUseElement; at: number; grown: number }[] = [];
        let x = ROOM;
        if (clef !== null) {
            const box = clef.getBoundingClientRect(), grown = CHANGED.test(clef.getAttribute("xlink:href") ?? "") ? CHANGED_BY : 1;
            placed.push({ sign: clef, at: x + origin - box.left, grown });
            x += box.width * grown + ROOM;
        }
        const boxes = key.map((sign) => sign.getBoundingClientRect());
        placed.push(...key.map((sign) => ({ sign, at: x + origin - boxes[0]!.left, grown: 1 })));
        return { placed, end: x + (boxes.length === 0 ? 0 : boxes.at(-1)!.right - boxes[0]!.left + ROOM) };
    });
    const width = Math.max(ROOM, ...rows.map((row) => row.end));
    return { width, signs: rows.flatMap((row) => row.placed).map(({ sign, at, grown }) => ({ sign: grownBy(sign, grown), by: left - width + at })) };
}

/** A copy of a sign, larger from its own left end on its own line of the staff. */
function grownBy(sign: SVGUseElement, by: number): SVGUseElement {
    const copy = sign.cloneNode() as SVGUseElement;
    copy.setAttribute("transform", copy.getAttribute("transform")!.replace(/scale\(([\d.]+)[^)]*\)/, (_, scale: string) => `scale(${Number(scale) * by})`));
    return copy;
}

/** Draws the opening in its bar of the row's own picture, `units` of the notes to a pixel; it moves with the bar and is seen only after a tile. */
export function drawOpening({ picture }: Strip, bar: number, left: number, { width, signs }: Opening, units: number): void {
    const measure = picture.querySelector(`g.measure[data-bar="${bar}"]`)!;
    const group = document.createElementNS("http://www.w3.org/2000/svg", "g");
    group.setAttribute("class", "opening");
    for (const line of measure.querySelectorAll<SVGPathElement>(":scope > g.staff > path")) {
        const drawn = line.cloneNode() as SVGPathElement;
        const height = line.getAttribute("d")!.split(" ")[1]!;
        drawn.setAttribute("d", `M${(left - width) * units} ${height} L${left * units} ${height}`);
        group.append(drawn);
    }
    for (const { sign, by } of signs) {
        const moved = document.createElementNS("http://www.w3.org/2000/svg", "g");
        moved.setAttribute("transform", `translate(${by * units}, 0)`);
        moved.append(sign);
        group.append(moved);
    }
    measure.append(group);
}
