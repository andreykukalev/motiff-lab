// The pencil's boundary tool on the iPad's score page (kit «Полка», canvas B-17; brief 4.3.11, 4.3.18): while it is on
// (`shown.tool`, page-phrase-state.ts) every boundary of the musician's phrases stands as a line with a ring at its
// foot, a tap sets a boundary at the nearest barline or note or takes away the one there (`phraseBoundary`), and a
// boundary dragged by its line goes to another stop, the two phrases it would make written beside the finger
// (`phraseMoved`). The piece's last barline is a stop too: a boundary there closes the last phrase (Andrei's answer of
// 22.12). Nothing here changes the phrases: Swift is told, and draws them again (page-phrases.ts).
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import { type SignSizes, boundaryCaption, boundaryDrop, boundaryTap, stopIn } from "../phrase-signs.js";
import { HOLD_SLOP } from "../../selection/selection-gesture.js";
import { token } from "../../layout/tokens.js";
import { documentPoint, post, state } from "./page-state.js";
import { button, moveTo } from "./page-phrase-elements.js";
import { endAnchor, endOf, onsetOf, sizes, systemBottom } from "./page-phrase-places.js";
import { paperTap, sheetOwner } from "./page-sheet.js";
import { phraseToolOn, shown } from "./page-phrase-state.js";

/** A boundary the tool shows: where it stands and whether it ends a phrase or divides one into parts. */
interface Boundary {
    at: number;
    /** The boundaries of its kind it may move between, with the ends it cannot pass. */
    around: number[];
    /** Whether the piece goes on unmarked after it (the last phrase's end). */
    last: boolean;
}

/**
 * Every boundary: each phrase's end between the piece's start and past its end (the last may stand at the end itself),
 * each part's between its phrase's ends.
 */
function boundaries(): Boundary[] {
    const ends = shown.phrases.map((phrase) => phrase.end);
    const found: Boundary[] = ends.map((at, index) => ({ at, around: [0, ...ends, (shown.pieceEnd ?? Infinity) + 1], last: index === ends.length - 1 }));
    for (const phrase of shown.phrases) {
        const cuts = (phrase.parts ?? []).slice(1).map((part) => part.tick);
        found.push(...cuts.map((at) => ({ at, around: [phrase.tick, ...cuts, phrase.end], last: false })));
    }
    return found;
}

/** Each boundary as a line down its system with a ring at its foot (canvas B-17), a touch target wide. */
export function drawBoundaries(geometry: ScoreGeometry, measures: SignSizes): void {
    const ring = Number.parseFloat(token("polka-measure-phrase-boundary-ring")) || 0;
    for (const boundary of boundaries()) {
        const at = endAnchor(geometry, boundary.at);
        if (at === null) {
            continue;
        }
        const top = at.staffTop - measures.commaAbove;
        const grip = button("phrase-boundary", { left: at.x - measures.target / 2, right: at.x + measures.target / 2, top, bottom: systemBottom(at.bar) + ring }, shown.boundaryLabel);
        grip.dataset.at = String(boundary.at);
    }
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
 * A tap while the boundary tool is on (page-taps.ts): on a boundary's line it takes that boundary away, on a bar it
 * sets one at the nearest barline or note, or takes away the one there; beside the bars, on the empty paper, it is the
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
    const grip = target?.closest<HTMLElement>("button.phrase-boundary");
    if (grip) {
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
let drag: { pointer: number; boundary: Boundary; x: number; y: number; moving: boolean; to: number | null } | null = null;
/** The click that ends a drag of a boundary is no tap on it. */
let swallowNextClick = false;

/** Listens for a boundary's line taken and dragged while the tool is on; once it moves, the page stays still under it. */
export function listenPhraseTool(): void {
    document.body.addEventListener("pointerdown", (event) => {
        const grip = event.target instanceof Element ? event.target.closest<HTMLElement>("button.phrase-boundary") : null;
        const geometry = state.geometry;
        const boundary = grip === null || geometry === null ? undefined : boundaries().find((each) => String(each.at) === grip.dataset.at);
        if (!phraseToolOn() || boundary === undefined || (event.pointerType === "mouse" && event.button !== 0)) {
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

/** The boundary follows the pointer from stop to stop: a dashed line where it would stand, and the two phrases it would make. */
function moveDrag(point: { x: number; y: number }): void {
    const geometry = state.geometry;
    if (drag === null || geometry === null) {
        return;
    }
    if (!drag.moving && Math.hypot(point.x - drag.x, point.y - drag.y) <= HOLD_SLOP) {
        return;
    }
    drag.moving = true;
    clearDragMarks();
    const { at, around, last } = drag.boundary;
    drag.to = boundaryDrop(around, at, stopAt(geometry, point.x, point.y));
    const where = drag.to === null ? null : endAnchor(geometry, drag.to);
    if (drag.to === null || where === null) {
        return;
    }
    const measures = sizes();
    const line = document.createElement("div");
    line.className = "phrase-split phrase-dragged";
    moveTo(line, where.x, where.staffTop - measures.commaAbove);
    line.style.height = `${systemBottom(where.bar) - where.staffTop + measures.commaAbove}px`;
    const index = around.indexOf(at);
    const words = boundaryCaption(shown.bars, around[index - 1], drag.to, last ? drag.to : around[index + 1], shown.pieceEnd);
    const caption = document.createElement("div");
    caption.className = "phrase-caption phrase-dragged";
    caption.textContent = words;
    caption.hidden = words === "";
    document.body.append(line, caption);
    moveTo(caption, point.x - caption.offsetWidth / 2, point.y - measures.target - caption.offsetHeight);
}

/** The drag ends: let go (`dropped`) where the boundary may stand, Swift moves it there; else everything stays. */
export function endDrag(dropped: boolean): void {
    if (drag === null) {
        return;
    }
    const { boundary, moving, to } = drag;
    drag = null;
    clearDragMarks();
    swallowNextClick = dropped && moving;
    if (dropped && moving && to !== null) {
        post({ phraseMoved: { from: boundary.at, to } });
    }
}

function clearDragMarks(): void {
    for (const old of document.querySelectorAll("body > .phrase-dragged")) {
        old.remove();
    }
}
