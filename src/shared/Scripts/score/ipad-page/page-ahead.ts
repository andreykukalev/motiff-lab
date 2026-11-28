// «Половина страницы заранее» on the iPad's score page (spec score-reading §4.1, v1.7 e-5; rules in ../page-turn.ts): the
// next page's top half over the top of the page in view, down to the line between its systems nearest the page's middle,
// a hairline at the line, and the page's own end below it, so the end of a page and the start of the next show at once
// (rule 2). The page in view stays the live one (the playhead, the notes sounding, a stroke being written on its end); the
// next page's top is a picture of it, its notes and the pencil's marks, laid exactly where that page shows once turned
// to. Only what is shown and how a press on it goes is here; when it shows is page-turning.ts's.
import { aheadCut, edgeTurn, halfLine, type Span } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { post, state } from "./page-state.js";

/** The picture shown, the page it lies over (from 1) and the line, in the document's pixels; null while none shows. */
let shown: { element: HTMLElement; page: number; line: number } | null = null;

/** Whether the next page's top half shows over the page in view. */
export function aheadShown(): boolean {
    return shown !== null;
}

/** Whether a place on `page` (from 1), `y` down the document, lies under the picture: out of sight. */
export function aheadCovers(page: number, y: number): boolean {
    return shown !== null && shown.page === page && y < shown.line;
}

/** A page's systems from top to bottom, with what they print above and below their staves, in the document's pixels. */
function spansOn(page: number): Span[] {
    const geometry = state.geometry;
    if (geometry === null) {
        return [];
    }
    return geometry.systems.flatMap((system, index) => (system.page !== page ? [] : [{
        top: Math.min(system.top, ...system.bars.map((bar) => geometry.bars[bar].ink.top)),
        bottom: Math.max(system.bottom, geometry.lineInkBottom(index)),
    }]));
}

/** Where the halves of the page `element` (page `page`, from 1) part, in the document's pixels; null where nothing parts. */
export function lineOn(element: HTMLElement, page: number): number | null {
    const box = element.getBoundingClientRect();
    return halfLine(spansOn(page), box.top + window.scrollY, box.bottom + window.scrollY);
}

/**
 * Shows the top half of `next` over `page` (page `number`, from 1) down to `line`: `next` copied with the pencil's marks
 * on it, cut at the gap before the line (`aheadCut`), on its paper. Both pages stand in one row at the same height
 * (score.css `data-turning`), so the document's heights compare. A press on it never reaches the page under it; a tap
 * there, away from the screen's edges (which turn as ever), calls `tapped`. Tells Swift where it is (`ahead`), so no
 * stroke begins on it.
 */
export function showAhead(page: HTMLElement, number: number, next: HTMLElement, line: number, tapped: () => void): void {
    hideAhead();
    const box = page.getBoundingClientRect();
    const left = box.left + window.scrollX;
    const top = box.top + window.scrollY;
    const element = document.createElement("div");
    element.id = "ahead";
    element.setAttribute("aria-hidden", "true");
    Object.assign(element.style, { left: `${left}px`, top: `${top}px`, width: `${box.width}px`, height: `${Math.max(0, line - top)}px` });
    const cut = document.createElement("div");
    cut.className = "ahead-cut";
    cut.style.height = `${Math.max(0, aheadCut(spansOn(number + 1), line) - top)}px`;
    const copy = next.cloneNode(true) as HTMLElement;
    cut.append(copy);
    const ink = document.getElementById("ink")?.cloneNode(true);
    if (ink instanceof SVGElement) {
        // The marks are drawn in the document's pixels: those of the next page land where it shows once turned to.
        ink.style.transform = `translate(${-(next.getBoundingClientRect().left + window.scrollX)}px, ${-top}px)`;
        cut.append(ink);
    }
    // The copies' ids would answer for the pages' own (a note's, a mark's); the glyphs Verovio defines stay.
    for (const named of cut.querySelectorAll("[id]:not(defs, defs *)")) {
        named.removeAttribute("id");
    }
    if (ink instanceof SVGElement) {
        // The copy of the marks keeps the layer's looks (score.css `#ink`); the page's own layer comes first by that id.
        ink.id = "ink";
    }
    element.append(cut);
    swallow(element, tapped);
    document.body.append(element);
    shown = { element, page: number, line };
    post({ ahead: { left, top, right: left + box.width, bottom: line } });
}

/** The page in view whole again: the picture goes, and Swift is told. */
export function hideAhead(): void {
    if (shown === null) {
        return;
    }
    shown.element.remove();
    shown = null;
    post({ ahead: null });
}

/** A press on the picture stays its own (E-score-22): none starts a selection, a playhead or a phrase's drag underneath. */
function swallow(element: HTMLElement, tapped: () => void): void {
    for (const name of ["pointerdown", "contextmenu"]) {
        element.addEventListener(name, (event) => event.stopPropagation());
    }
    element.addEventListener("click", (event) => {
        // At the screen's edge the tap turns as anywhere else (page-taps.ts, page-turning.ts edgeTapped).
        if (edgeTurn(event.clientX, window.innerWidth, parseFloat(token("h-touch")) || 0) !== 0) {
            return;
        }
        event.stopPropagation();
        tapped();
    });
}
