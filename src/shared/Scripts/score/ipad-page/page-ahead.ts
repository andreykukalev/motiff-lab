// «Половина страницы заранее» on the iPad's score page (spec score-reading §4.1, v1.7 e-5; rules in ../page-turn.ts): the
// next page's top half over the top of the page in view, down to the line between its systems nearest the page's middle,
// a hairline at the line, and the page's own end below it, so the end of a page and the start of the next show at once
// (rule 2). The page in view stays the live one (the playhead, the notes sounding, a stroke being written on its end); the
// next page's top is a picture of it, its notes and the pencil's marks, laid exactly where that page shows once turned
// to, and made again when they change. The selection, the bookmarks and the rings are drawn over the pages, not on them,
// so the picture shows none of them. Only what is shown and how a press on it goes is here; when it shows is
// page-turning.ts's and page-following.ts's.
import { aheadCut, edgeTurn, halfLine, type Span } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { HOLD_MS } from "../../selection/selection-gesture.js";
import { post, state } from "./page-state.js";

/** Where the halves of a page part, in the document's pixels: the line, and how far down the next page shows above it. */
export interface AheadPart {
    line: number;
    cut: number;
}

/**
 * The picture shown, the page it lies over (from 1), its line, what makes it again when the next page or the marks
 * change, and the frame it is made again in, when one is asked for.
 */
let shown: { element: HTMLElement; page: number; line: number; watch: MutationObserver; frame: number } | null = null;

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

/**
 * Where the halves of the page `element` (page `page`, from 1) part, in the document's pixels; null where nothing parts,
 * or where a system of the next page crosses the line with none above it (`aheadCut`): then the page turns whole.
 */
export function partOn(element: HTMLElement, page: number): AheadPart | null {
    const box = element.getBoundingClientRect();
    const line = halfLine(spansOn(page), box.top + window.scrollY, box.bottom + window.scrollY);
    const cut = line === null ? null : aheadCut(spansOn(page + 1), line);
    return line === null || cut === null ? null : { line, cut };
}

/**
 * Shows the top half of `next` over `page` (page `number`, from 1) down to `part`'s line: `next` copied with the pencil's
 * marks on it, cut at `part`'s cut, on its paper. Both pages stand in one row at the same height (score.css
 * `data-turning`), so the document's heights compare. A press on it never reaches the page under it; a tap there, away
 * from the screen's edges (which turn as ever), calls `tapped`. The picture is made again when the next page's notes or
 * the marks change (a stroke, an undo, a ring). Tells Swift where it is (`ahead`), so no stroke begins on it.
 */
export function showAhead(page: HTMLElement, number: number, next: HTMLElement, part: AheadPart, tapped: () => void): void {
    hideAhead();
    const box = page.getBoundingClientRect();
    const left = box.left + window.scrollX;
    const top = box.top + window.scrollY;
    const element = document.createElement("div");
    element.id = "ahead";
    element.setAttribute("aria-hidden", "true");
    Object.assign(element.style, { left: `${left}px`, top: `${top}px`, width: `${box.width}px`, height: `${Math.max(0, part.line - top)}px` });
    const cut = document.createElement("div");
    cut.className = "ahead-cut";
    cut.style.height = `${Math.max(0, part.cut - top)}px`;
    cut.append(pageCopy(next), ...inkCopy(next, top));
    element.append(cut);
    swallow(element, tapped);
    document.body.append(element);
    // Made again at most once a frame: the page's copy only when the next page changed, the marks' whenever they did
    // (a stroke, an undo, the eraser moving).
    let notes = false;
    const watch = new MutationObserver((records) => {
        notes ||= records.some((record) => next.contains(record.target));
        if (shown === null || shown.frame !== 0) {
            return;
        }
        shown.frame = requestAnimationFrame(() => {
            if (notes) {
                cut.firstElementChild?.replaceWith(pageCopy(next));
            }
            cut.querySelector(":scope > #ink")?.remove();
            cut.append(...inkCopy(next, top));
            notes = false;
            if (shown !== null) {
                shown.frame = 0;
            }
        });
    });
    for (const watched of [next, document.getElementById("ink")]) {
        if (watched !== null) {
            watch.observe(watched, { subtree: true, childList: true, attributes: true, characterData: true });
        }
    }
    shown = { element, page: number, line: part.line, watch, frame: 0 };
    post({ ahead: { left, top, right: left + box.width, bottom: part.line } });
}

/** The page in view whole again: the picture goes, with a remake asked for, and Swift is told. */
export function hideAhead(): void {
    if (shown === null) {
        return;
    }
    cancelAnimationFrame(shown.frame);
    shown.watch.disconnect();
    shown.element.remove();
    shown = null;
    post({ ahead: null });
}

/** A copy of the next page whose ids answer for nothing of the pages: the glyphs Verovio defines stay, and the pictures' own (restyle). */
function pageCopy(next: HTMLElement): Node {
    const copy = next.cloneNode(true) as HTMLElement;
    for (const svg of copy.querySelectorAll<SVGSVGElement>("svg[id]")) {
        restyle(svg);
    }
    for (const named of copy.querySelectorAll("[id]:not(svg, defs, defs *)")) {
        named.removeAttribute("id");
    }
    return copy;
}

/**
 * A copy of the pencil's marks, drawn in the document's pixels: moved so those of the next page land where it shows once
 * turned to, the next page's top `top` down the document. It keeps the layer's id, so its looks (score.css `#ink`); the
 * page's own layer comes first by it. None with no layer.
 */
function inkCopy(next: HTMLElement, top: number): SVGElement[] {
    const ink = document.getElementById("ink")?.cloneNode(true);
    if (!(ink instanceof SVGElement)) {
        return [];
    }
    ink.style.transform = `translate(${-(next.getBoundingClientRect().left + window.scrollX)}px, ${-top}px)`;
    for (const named of ink.querySelectorAll("[id]")) {
        named.removeAttribute("id");
    }
    return [ink];
}

/**
 * A copy of an engraved page's picture keeps its looks under an id of its own: Verovio scopes its style by the picture's
 * id (`#id path {stroke: currentColor}`, the staff lines), so the copy's style names the new one. The music font is the
 * page's own, defined once already, so the copy does not carry it again.
 */
function restyle(svg: SVGSVGElement): void {
    const was = `#${svg.id}`;
    svg.id = `${svg.id}-ahead`;
    for (const style of svg.querySelectorAll("style")) {
        const text = (style.textContent ?? "").replace(/@font-face\s*\{[^}]*\}/g, "").split(was).join(`#${svg.id}`);
        if (text.trim() === "") {
            style.remove();
        } else {
            style.textContent = text;
        }
    }
}

/**
 * A press on the picture stays its own (E-score-22): none starts a selection, a playhead or a phrase's drag underneath,
 * and a long press is no tap (a browser may send its click after one).
 */
function swallow(element: HTMLElement, tapped: () => void): void {
    let pressed = -Infinity;
    element.addEventListener("pointerdown", (event) => {
        event.stopPropagation();
        pressed = performance.now();
    });
    element.addEventListener("contextmenu", (event) => event.stopPropagation());
    element.addEventListener("click", (event) => {
        // At the screen's edge the tap turns as anywhere else (page-taps.ts, page-turning.ts edgeTapped).
        if (edgeTurn(event.clientX, window.innerWidth, parseFloat(token("h-touch")) || 0) !== 0) {
            return;
        }
        event.stopPropagation();
        if (performance.now() - pressed < HOLD_MS) {
            tapped();
        }
    });
}
