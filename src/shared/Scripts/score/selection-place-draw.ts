// What the score draws for selection by the place of the touch (v0.6.2, #601; the audit's W3.14), as the roll does in
// roll-place-draw.ts: the selection's two edges over the band, each a mark the band's height that the stylesheet draws as
// the kit's corner bracket at its bottom and, while the handles show, its ring under its foot (score.css `.sel-edge`,
// 17.12 and 21.12), and while a
// gesture runs its overlays: the old selection
// dashed while a new one would replace it (`.sel-ghost`), the rectangle drawn (`.sel-trace`), the addition dashed while
// extending (`.sel-add`) and pale ticks where a moving edge can stop (`.sel-target`). The layer (selection-place-layer.ts)
// takes the presses and says what to show; this only draws it, in the score's content pixels.

import { token } from "../layout/tokens.js";
import type { Rect } from "./page-reader.js";
import type { ScoreBar, ScoreGeometry } from "./score-geometry.js";
import { setBox } from "./selection-boxes.js";
import type { TickRange } from "../selection/selection-gesture.js";
import { type EdgeHandle, type Place, type PlaceBox, type PlaceGesture, edgeHandles, targetLines } from "../selection/selection-places.js";
import { type Point, traceBox } from "../selection/selection-rect.js";

const GHOST_CLASS = "sel-ghost";
const ADD_CLASS = "sel-add";
const EDGE_CLASS = "sel-edge";
const TARGET_CLASS = "sel-target";
const TRACE_CLASS = "sel-trace";
const OVERLAYS = [GHOST_CLASS, ADD_CLASS, TARGET_CLASS, TRACE_CLASS];

/** What a gesture under way shows over the score. */
export interface PlaceShown {
    /** The selection when the gesture began, and what the gesture would select now; null for none. */
    selection: TickRange | null;
    preview: TickRange | null;
    phase: PlaceGesture["phase"];
    /** Where the press began and where the pointer is now, in content pixels. */
    from: Point;
    at: Point;
    /** The lines a moving edge can stop at; asked only while an edge moves. */
    lines(): readonly number[];
    /** Where a line of a bar stands across it. */
    lineX(bar: ScoreBar, line: number): number;
}

/**
 * The selection's edges over the band's boxes (the first's start, the last's end), the one a gesture holds (`hot`)
 * lit, with their rings unless `rings` is false (`plain`: the brackets alone); with no boxes none, and the edges drawn
 * before go.
 */
export function drawEdges(root: HTMLElement, boxes: readonly PlaceBox[], hot: Place | undefined, rings = true): void {
    for (const old of root.querySelectorAll(`:scope > .${EDGE_CLASS}`)) {
        old.remove();
    }
    if (boxes.length === 0) {
        return;
    }
    const [start, end] = edgeHandles(boxes);
    root.append(edge("start", start, boxes[0].top, hot === "edge-start", rings));
    root.append(edge("end", end, boxes[boxes.length - 1].top, hot === "edge-end", rings));
}

/**
 * The rings of the edges drawn over `boxes`, where score.css hangs them under the feet (`.sel-edge::after`: half the
 * brackets' width down, then half the ring), and how far round their centres a press takes them: half a touch target
 * (kit rules, «кольцо 18 в зоне 44»; Andrei, 2026-12-18, answer 2; E-pagecursor-3). The edges
 * are still drawn down to their feet (`edgeHandles`).
 */
export function edgeRings(root: Element, boxes: readonly PlaceBox[]): { rings: EdgeHandle[]; reach: number } {
    const measure = (name: string): number => Number.parseFloat(token(name, root)) || 0;
    const drop = (measure("polka-measure-place-bracket-width") + measure("polka-measure-place-ring")) / 2;
    return { rings: edgeHandles(boxes).map(({ x, y }) => ({ x, y: y + drop })), reach: measure("polka-size-touch-min") / 2 };
}

/**
 * An edge from `top` down to `handle`, its foot, under which score.css hangs its ring (`.sel-edge::after`; none on a
 * `plain` edge), where the layer's `handleAt` takes a press on it (`edgeRings`).
 */
function edge(which: "start" | "end", handle: EdgeHandle, top: number, hot: boolean, ring: boolean): HTMLElement {
    const element = document.createElement("div");
    element.className = `${EDGE_CLASS} ${which}${hot ? " hot" : ""}${ring ? "" : " plain"}`;
    element.setAttribute("aria-hidden", "true");
    element.style.left = `${handle.x}px`;
    element.style.top = `${top}px`;
    element.style.height = `${Math.max(4, handle.y - top)}px`;
    return element;
}

/** The old selection dashed while a new one is drawn, the addition dashed while extending, the targets while an edge moves. */
export function drawOverlays(root: HTMLElement, geometry: ScoreGeometry, shown: PlaceShown): void {
    clearOverlays(root);
    const { selection, preview, phase } = shown;
    // The old selection dashed while a new one would replace it; while the rectangle covers no music it shows as it is.
    if (selection !== null && preview !== null && (phase === "draw" || phase === "bar")) {
        boxes(root, GHOST_CLASS, geometry.band(selection.start, selection.end));
    }
    if (phase === "draw") {
        boxes(root, TRACE_CLASS, [traceBox(shown.from, shown.at)], false);
    }
    if (selection !== null && preview !== null && phase === "extend") {
        boxes(root, ADD_CLASS, [
            ...(preview.start < selection.start ? geometry.band(preview.start, selection.start) : []),
            ...(preview.end > selection.end ? geometry.band(selection.end, preview.end) : []),
        ]);
    }
    if (preview !== null && phase === "edge") {
        targets(root, geometry, targetLines(preview, shown.lines()), shown);
    }
}

export function clearOverlays(root: HTMLElement): void {
    for (const old of root.querySelectorAll(OVERLAYS.map((name) => `:scope > .${name}`).join(", "))) {
        old.remove();
    }
}

/** Boxes over the score, at least 4 pixels each way (`least`), or exactly as given (the rectangle drawn). */
function boxes(root: HTMLElement, className: string, runs: readonly Rect[], least = true): void {
    for (const run of runs) {
        const box = document.createElement("div");
        box.className = className;
        box.setAttribute("aria-hidden", "true");
        if (least) {
            setBox(box, run);
        } else {
            box.style.left = `${run.left}px`;
            box.style.top = `${run.top}px`;
            box.style.width = `${run.right - run.left}px`;
            box.style.height = `${run.bottom - run.top}px`;
        }
        root.append(box);
    }
}

/** Pale ticks on the system under the pointer, at each line the moving edge can stop at. */
function targets(root: HTMLElement, geometry: ScoreGeometry, lines: readonly number[], shown: PlaceShown): void {
    const system = geometry.barNear(shown.at.x, shown.at.y)?.system;
    for (const bar of geometry.bars) {
        if (bar.system !== system) {
            continue;
        }
        for (const line of lines) {
            if (line < bar.tick || line >= bar.end) {
                continue;
            }
            const tick = document.createElement("div");
            tick.className = TARGET_CLASS;
            tick.setAttribute("aria-hidden", "true");
            tick.style.left = `${shown.lineX(bar, line)}px`;
            tick.style.top = `${bar.top}px`;
            root.append(tick);
        }
    }
}
