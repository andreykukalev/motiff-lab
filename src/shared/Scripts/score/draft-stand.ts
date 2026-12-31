// The clefs in force at the left of the draft's sheet (kit «Полка», «Дорожки»; canvas DR-23): drawn once more from a row's own
// picture, they stand while its notes go under them. draft-sheet.ts says which clef is in force.
import type { Clef, Strip } from "./draft-strip.js";

/** The clefs that stand at the left while the notes go under them. */
export interface Standing {
    room: HTMLElement;
    signs: SVGUseElement[];
    width: number;
}

/** The brace, the staves' beginning and their clefs, drawn once more to stand while the notes go under them. */
export function standing(strip: Strip): Standing {
    const room = element("div", "stand");
    const signs = strip.clefs.map((clefs) => clefs[0]?.sign.cloneNode() as SVGUseElement);
    const picture = strip.picture.cloneNode(false) as SVGSVGElement;
    const within = strip.picture.querySelector("svg.definition-scale")!.cloneNode(false) as SVGSVGElement;
    const margin = strip.picture.querySelector("g.page-margin")!.cloneNode(false) as SVGGElement;
    const lines = strip.picture.querySelector("g.measure")!.querySelectorAll(":scope > g.staff > path");
    margin.append(...[...strip.picture.querySelectorAll("g.system")].slice(0, 1).flatMap((system) => [...system.querySelectorAll(":scope > path, :scope > g.grpSym")])
        .concat([...lines]).map((part) => part.cloneNode(true)), ...signs.filter(Boolean));
    within.append(margin);
    picture.append(within);
    room.append(picture);
    const width = Math.max(0, ...strip.clefs.map((clefs) => clefs[0]?.right ?? 0)) + CLEF_ROOM;
    Object.assign(room.style, { width: `${width}px`, height: `${strip.height}px`, marginBottom: `${-strip.height}px` });
    return { room, signs, width };
}

/** The room between a clef that stands and its shadow, in pixels. */
const CLEF_ROOM = 6;

/** The clef `index` of a staff in the place of its first one, at that one's size. */
export function show(clefs: Clef[], index: number, sign: SVGUseElement | undefined): void {
    const [from, first] = [clefs[index]?.sign, clefs[0]?.sign];
    if (sign === undefined || from === undefined || first === undefined || sign.getAttribute("xlink:href") === from.getAttribute("xlink:href")) return;
    const at = (clef: SVGUseElement): string[] => clef.getAttribute("transform")!.split(/[(,)]/);
    const [, x, , , ...scale] = at(first);
    sign.setAttribute("xlink:href", from.getAttribute("xlink:href")!);
    sign.setAttribute("transform", `translate(${x}, ${at(from)[2]}) scale(${scale.filter(Boolean).join(",")})`);
}

export function element<Name extends keyof HTMLElementTagNameMap>(name: Name, className: string): HTMLElementTagNameMap[Name] {
    const made = document.createElement(name);
    made.className = className;
    return made;
}
