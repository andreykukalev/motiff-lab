// «Половина страницы заранее» on the iPad's score page (spec score-reading §4.1, v1.7 e-5; rules in ../page-turn.ts): the
// next page's top half over the top of what shows of the page in view (the page whole in the room, or its last screen at
// «По ширине»), down to the line between its systems nearest the middle, a hairline at the line, and the page's own end
// below it, so the end of a page and the start of the next show at once (rule 2). The page in view stays the live one
// (the playhead, the notes sounding, a stroke being written on its end); the next page's top is a picture of it, its
// notes and the pencil's marks, laid exactly where that page shows once turned to, and made again when they change. The
// selection, the bookmarks and the rings are drawn over the pages, not on them, so the picture shows none of them. Only
// what is shown and how a press on it goes is here; when it shows is page-turning.ts's and page-following.ts's.
import { aheadHalves, edgeTurn, type Span } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { HOLD_MS } from "../../selection/selection-gesture.js";
import { byKit, post, state } from "./page-state.js";

/**
 * Where the halves of a page part, in the document's pixels: the line, how far down the next page shows above it, and
 * how far the page is scrolled within itself (`shift`: the next page's top lies that much below its own place).
 */
export interface AheadPart {
    line: number;
    cut: number;
    shift: number;
}

/**
 * The picture shown, the page it lies over (from 1), its line and where the page was scrolled to under it, what makes it
 * again when the next page or the marks change, and the frame it is made again in, when one is asked for.
 */
let shown: { element: HTMLElement; page: number; line: number; shift: number; watch: MutationObserver; frame: number } | null = null;

/** Told whenever the half comes or goes (page-selection.ts: the selection's menu goes while the half covers it, E-score-26). */
let changed: () => void = () => {};

/** Who is told when the half comes or goes: one listener, the selection's menu. */
export function onAheadChanged(listener: () => void): void {
    changed = listener;
}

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
 * Where the halves of the page `element` (page `page`, from 1) part, in the document's pixels: over the page where it is
 * whole in a room `room` high, else (`within`: «По ширине») over the room once the page is scrolled to its last screen.
 * Null where nothing parts, where a system of the next page crosses the line with none above it (`aheadHalves`), or on a
 * page taller than the room anywhere else: then it scrolls or turns whole.
 */
export function partOn(element: HTMLElement, page: number, room: number, within: boolean): AheadPart | null {
    const box = element.getBoundingClientRect();
    const whole = box.height <= room + 1;
    const lowest = document.documentElement.scrollHeight - window.innerHeight;
    if (!whole && (!within || window.scrollY < lowest - 1)) {
        return null;
    }
    const shift = whole ? 0 : window.scrollY;
    const top = whole ? box.top + window.scrollY : shift;
    const bottom = whole ? box.bottom + window.scrollY : Math.min(box.bottom + window.scrollY, shift + room);
    const halves = aheadHalves(spansOn(page), spansOn(page + 1), top, bottom, shift);
    return halves === null ? null : { ...halves, shift };
}

/**
 * The page scrolled within itself under the picture (a finger, at «По ширине»): the picture lies on the document and
 * would ride away with it, so it goes.
 */
export function hideAheadScrolledAway(): void {
    if (shown !== null && Math.abs(window.scrollY - shown.shift) > 1) {
        hideAhead();
    }
}

/**
 * Shows the top half of `next` over `page` (page `number`, from 1) down to `part`'s line, from where `next`'s top comes
 * once turned to (`part`'s shift below the page's top): `next` copied with the pencil's marks on it, cut at `part`'s cut,
 * on its paper. Both pages stand in one row at the same height (score.css
 * `data-turning`), so the document's heights compare. A press on it never reaches the page under it; a tap there, away
 * from the screen's edges (which turn as ever), calls `tapped`. The picture is made again when the next page's notes or
 * the marks change (a stroke, an undo, a ring). Tells Swift where it is (`ahead`), so no stroke begins on it, and the
 * listener (`onAheadChanged`).
 */
export function showAhead(page: HTMLElement, number: number, next: HTMLElement, part: AheadPart, tapped: () => void): void {
    hideAhead();
    const box = page.getBoundingClientRect();
    const left = box.left + window.scrollX;
    const top = box.top + window.scrollY;
    // Where the next page's top comes, and from where the picture covers: on a page scrolled within itself from the room's
    // top, so none of the page shows over the next one's top edge.
    const from = top + part.shift;
    const lid = Math.min(from, Math.max(top, part.shift));
    const element = document.createElement("div");
    element.id = "ahead";
    element.setAttribute("aria-hidden", "true");
    Object.assign(element.style, { left: `${left}px`, top: `${lid}px`, width: `${box.width}px`, height: `${Math.max(0, part.line - lid)}px` });
    const cut = document.createElement("div");
    cut.className = "ahead-cut";
    cut.style.marginTop = `${from - lid}px`;
    cut.style.height = `${Math.max(0, part.cut - from)}px`;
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
            cut.querySelector(":scope > .ink")?.remove();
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
    shown = { element, page: number, line: part.line, shift: part.shift, watch, frame: 0 };
    post({ ahead: { left, top: lid, right: left + box.width, bottom: part.line } });
    changed();
}

/** The page in view whole again: the picture goes, with a remake asked for, and Swift and the listener are told. */
export function hideAhead(): void {
    if (shown === null) {
        return;
    }
    cancelAnimationFrame(shown.frame);
    shown.watch.disconnect();
    shown.element.remove();
    shown = null;
    post({ ahead: null });
    changed();
}

/**
 * A copy of the next page whose ids answer for nothing of the pages but its picture's own (exported for the tests): Verovio
 * scopes the picture's style by that id (`#id path {stroke: currentColor}`, the staff lines), so the page's own style,
 * already in the document, draws the copy too, and the copy's glyphs are the page's (its definitions' ids go, so they
 * name the page's). The copy brings no style of its own: a style put into the document makes the browser work out the
 * look of every page again, which grows with the piece (the spec's check 8; r-1), and the music font is the page's.
 */
export function pageCopy(next: HTMLElement): HTMLElement {
    const copy = next.cloneNode(true) as HTMLElement;
    const picture = copy.querySelector(":scope > svg");
    for (const style of copy.querySelectorAll("style")) {
        style.remove();
    }
    for (const named of copy.querySelectorAll("[id]")) {
        if (named !== picture) {
            named.removeAttribute("id");
        }
    }
    return copy;
}

/**
 * A copy of the pencil's marks, drawn in the document's pixels: moved so those of the next page land where it shows once
 * turned to, the next page's top `top` down the document. It looks as the layer does (score.css `#ahead .ink`) and has no
 * id: a second element by the layer's id makes every look-up of it walk the whole document, which grows with the piece
 * (the spec's check 8; r-1). None with no layer.
 */
function inkCopy(next: HTMLElement, top: number): SVGElement[] {
    const ink = document.getElementById("ink")?.cloneNode(true);
    if (!(ink instanceof SVGElement)) {
        return [];
    }
    ink.style.transform = `translate(${-(next.getBoundingClientRect().left + window.scrollX)}px, ${-top}px)`;
    for (const named of [ink, ...ink.querySelectorAll("[id]")]) {
        named.removeAttribute("id");
    }
    ink.classList.add("ink");
    return [ink];
}

/**
 * A press on the picture stays its own (E-score-22): none starts a selection, a playhead or a phrase's drag underneath,
 * and a long press is no tap (a browser may send its click after one). By the kit's gestures a tap at the screen's edge is
 * a tap on the picture too; by the modes of before it turns there as anywhere else (page-turning.ts edgeTapped).
 */
function swallow(element: HTMLElement, tapped: () => void): void {
    let pressed = -Infinity;
    let kit = false;
    element.addEventListener("pointerdown", (event) => {
        event.stopPropagation();
        pressed = performance.now();
        kit = byKit(event.pointerType);
    });
    element.addEventListener("contextmenu", (event) => event.stopPropagation());
    element.addEventListener("click", (event) => {
        if (!kit && edgeTurn(event.clientX, window.innerWidth, parseFloat(token("h-touch")) || 0) !== 0) {
            return;
        }
        event.stopPropagation();
        if (performance.now() - pressed < HOLD_MS) {
            tapped();
        }
    });
}
