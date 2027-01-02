// The pencil's boundary tool on the iPad's score page (kit «Полка», canvas B-17; brief 4.3.11, 4.3.18): while it is on
// (`shown.tool`, page-phrase-state.ts) every boundary of the musician's phrases stands as a line with a ring at its
// foot, a tap sets a boundary at the nearest barline or note or takes away the one there (`phraseBoundary`), and a
// boundary dragged by its line goes to another stop, the phrases it would end and start written beside the finger
// (`phraseMoved`). The piece's last barline is a stop too: a boundary there closes the last phrase (Andrei's answer of
// 22.12). Nothing here changes the phrases: Swift is told, and draws them again (page-phrases.ts).
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import { type PhraseBoundary, type SignSizes, boundaryCaption, boundaryDrop, boundaryTap, phraseBoundaries, stopIn } from "../phrase-signs.js";
import type { Rect } from "../page-reader.js";
import { HOLD_SLOP } from "../../selection/selection-gesture.js";
import { token } from "../../layout/tokens.js";
import { documentPoint, post, state, windowShift } from "./page-state.js";
import { button, fitTo, moveTo } from "./page-phrase-elements.js";
import { endAnchor, endOf, onsetOf, sizes, startAnchor, systemBottom } from "./page-phrase-places.js";
import { paperTap, sheetOwner } from "./page-sheet.js";
import { phraseToolOn, shown } from "./page-phrase-state.js";

/** Every boundary of the phrases told, as the tool shows and moves it. */
function boundaries(): PhraseBoundary[] {
    return phraseBoundaries(shown.phrases, shown.pieceEnd);
}

/** Where a boundary's line stands at `tick`: at the end of what it ends, or, with no phrase before it, at the start of its phrase. */
function lineAt(geometry: ScoreGeometry, { before }: PhraseBoundary, tick: number): ReturnType<typeof endAnchor> {
    return before === null ? startAnchor(geometry, tick) : endAnchor(geometry, tick);
}

/** Each boundary as a line down its system with a ring at its foot (canvas B-17), a touch target wide. */
export function drawBoundaries(geometry: ScoreGeometry, measures: SignSizes): void {
    for (const boundary of boundaries()) {
        const box = gripBox(geometry, boundary, boundary.at, measures);
        if (box !== null) {
            button("phrase-boundary", box, shown.boundaryLabel).dataset.at = String(boundary.at);
        }
    }
}

/** A boundary's line with its ring where it stands at `tick`; null where nothing is shown there. */
function gripBox(geometry: ScoreGeometry, boundary: PhraseBoundary, tick: number, measures: SignSizes): Rect | null {
    const at = lineAt(geometry, boundary, tick);
    if (at === null) {
        return null;
    }
    const ring = Number.parseFloat(token("polka-measure-phrase-boundary-ring")) || 0;
    return { left: at.x - measures.target / 2, right: at.x + measures.target / 2, top: at.staffTop - measures.commaAbove, bottom: systemBottom(at.bar) + ring };
}

/**
 * The stop of the boundary tool nearest a point: a barline or a note's start of the bar there; undefined off the bars.
 * In the piece's last bar its right barline is the piece's end: past the last note the boundary lands there and
 * closes the last phrase.
 */
function stopAt(geometry: ScoreGeometry, x: number, y: number): number | undefined {
    const bar = geometry.barNear(x, y);
    if (bar === undefined) {
        return undefined;
    }
    // The bar's time as the playhead crosses it (ScoreGeometry.tickAt), to the barline where it ends.
    const points = geometry.onsets(bar, onsetOf).map((tick) => ({ tick, x: geometry.playhead(tick, onsetOf)?.x ?? bar.left }));
    return stopIn({ ...bar, end: endOf(bar) }, points, x);
}

/**
 * A tap while the boundary tool is on (page-taps.ts): on «Разделить здесь» it sets the boundary offered, on a boundary's line it
 * takes that boundary away, on a bar it sets one at the nearest barline or note, or takes away the one there; beside the bars, on the empty paper, it is the
 * paper's, which brings back panels put away in «Ещё» (kit rules, «Скрыть панели»). False while the tool is off, and in
 * sight-reading: the tap is the page's. With the tool on a tap never places the cursor or chooses a bar.
 */
export function phraseToolTap(event: MouseEvent, target: Element | null, bar: ScoreBar | undefined): boolean {
    if (!phraseToolOn()) {
        return false;
    }
    if (swallowNextClick) {
        swallowNextClick = false;
        return true;
    }
    const geometry = state.geometry;
    const divide = target?.closest<HTMLElement>("button.phrase-divide");
    const grip = target?.closest<HTMLElement>("button.phrase-boundary");
    if (divide) {
        post({ phraseBoundary: { set: Number(divide.dataset.at) } });
    } else if (grip) {
        post({ phraseBoundary: { remove: Number(grip.dataset.at) } });
    } else if (geometry !== null && bar !== undefined) {
        const point = documentPoint(event);
        const at = stopAt(geometry, point.x, point.y);
        const asked = at === undefined ? null : boundaryTap(boundaries().map((boundary) => boundary.at), at);
        if (asked !== null) {
            post({ phraseBoundary: asked });
        }
    } else if (geometry !== null) {
        paperTap(sheetOwner(documentPoint(event)));
    }
    return true;
}

/** The boundary a pointer holds by its line: where the press came down, and where it would be let go now. */
let drag: { pointer: number; boundary: PhraseBoundary; x: number; y: number; moving: boolean; to: number | null } | null = null;
/** The click that ends a drag of a boundary is no tap on it. */
let swallowNextClick = false;

/** Listens for a boundary's line taken and dragged while the tool is on; once it moves, the page stays still under it. */
export function listenPhraseTool(): void {
    document.body.addEventListener("pointerdown", (event) => {
        const grip = event.target instanceof Element ? event.target.closest<HTMLElement>("button.phrase-boundary") : null;
        const geometry = state.geometry;
        const boundary = grip === null || geometry === null ? undefined : boundaries().find((each) => String(each.at) === grip.dataset.at);
        if (!phraseToolOn() || grip === null || boundary === undefined || (event.pointerType === "mouse" && event.button !== 0)) {
            return;
        }
        endDrag(false);
        swallowNextClick = false;
        drag = { pointer: event.pointerId, boundary, ...documentPoint(event), moving: false, to: null };
    });
    window.addEventListener("pointermove", (event) => {
        if (drag?.pointer === event.pointerId) {
            moveDrag(documentPoint(event));
        }
    });
    window.addEventListener("pointerup", (event) => {
        if (drag?.pointer === event.pointerId) {
            endDrag(true);
        }
    });
    window.addEventListener("pointercancel", (event) => {
        if (drag?.pointer === event.pointerId) {
            endDrag(false);
        }
    });
}

/** The boundary follows the pointer from stop to stop, its line with the ring, and beside the finger stand the phrases it would end and start (canvas B-17). */
function moveDrag(point: { x: number; y: number }): void {
    const geometry = state.geometry;
    if (drag === null || geometry === null) {
        return;
    }
    if (!drag.moving && Math.hypot(point.x - drag.x, point.y - drag.y) <= HOLD_SLOP) {
        return;
    }
    drag.moving = true;
    clearCaption();
    const measures = sizes();
    drag.to = boundaryDrop(drag.boundary, stopAt(geometry, point.x, point.y));
    const stands = drag.to ?? drag.boundary.at;
    standGrip(geometry, drag.boundary, stands, measures);
    const words = boundaryCaption(shown.bars, drag.boundary, stands, shown.pieceEnd);
    const caption = document.createElement("div");
    caption.className = "phrase-caption";
    caption.textContent = words;
    caption.hidden = words === "";
    document.body.append(caption);
    const right = point.x + measures.target / 2;
    const fits = right + caption.offsetWidth <= visibleRight();
    moveTo(caption, fits ? right : point.x - measures.target / 2 - caption.offsetWidth, point.y - caption.offsetHeight / 2);
}

/** The right edge of what is seen of the page, at its zoom, in the document's pixels: in «По страницам» the document is as wide as all the pages. */
function visibleRight(): number {
    const view = window.visualViewport;
    return (view === null ? document.documentElement.clientWidth : view.offsetLeft + view.width) - windowShift().x;
}

/** Stands the boundary's line at `tick`: the one drawn now, as the signs may be drawn again while it is led. */
function standGrip(geometry: ScoreGeometry, boundary: PhraseBoundary, tick: number, measures: SignSizes): void {
    const box = gripBox(geometry, boundary, tick, measures);
    const grip = document.querySelector<HTMLElement>(`button.phrase-boundary[data-at="${boundary.at}"]`);
    if (box !== null && grip !== null) {
        fitTo(grip, box);
    }
}

/** The drag ends: let go (`dropped`) where the boundary may stand, Swift moves it there, and its line stands there already; else the line goes back. */
export function endDrag(dropped: boolean): void {
    if (drag === null) {
        return;
    }
    const { boundary, moving, to } = drag;
    drag = null;
    clearCaption();
    swallowNextClick = dropped && moving;
    if (dropped && moving && to !== null) {
        post({ phraseMoved: { from: boundary.at, to } });
    } else if (moving && state.geometry !== null) {
        standGrip(state.geometry, boundary, boundary.at, sizes());
    }
}

function clearCaption(): void {
    document.querySelector("body > .phrase-caption")?.remove();
}
