// Who selects on the score, and how (#511 sections 2, 4.1 and 12.3): whether a press takes a selection's handle, how far
// and how long a press goes before it is a drag or a hold, and how an edge snaps. The presses themselves are the place
// layer's (score/selection-place-layer.ts). The Pen owns the stylus: while it is on, the stylus writes everywhere, over the
// handles too, and a finger keeps its own moves. Pure; nothing here touches the DOM.

/**
 * Whether a press on a selection handle takes it (#511 4.1): the host's rule where it gives one, else a finger always and
 * the pen and the mouse unless the Pen is on, where they write over the handles as everywhere.
 */
export function handleTakes(pointerType: string, rule: boolean | undefined, penOn: boolean): boolean {
    return rule ?? (pointerType === "touch" || !penOn);
}

/**
 * Whether the selection's handles show and take a press (v0.5.7, #543 4.2, the lead's decision 3): always before the modes
 * (no mode), and under them only in Select; in Navigate, Edit notes and the Pen the band stays without them.
 */
export function handlesShown(mode: string | null | undefined): boolean {
    return mode === null || mode === undefined || mode === "select";
}

/** A pointer as a gesture keeps it, and as a new press names it. */
export interface PointerKind {
    pointerType: string;
}

/**
 * Whether a press means that the gesture under way lost its end (#543 9): a primary pointer of the same type as the one
 * holding the gesture comes down only once that one has lifted (one pen, one mouse, a first finger with none down), so the
 * gesture is stale, its pointerup or pointercancel lost, and it ends as cancelled instead of blocking every press after it.
 */
export function staleGesture(held: PointerKind, press: PointerKind & { isPrimary: boolean }): boolean {
    return press.isPrimary && press.pointerType === held.pointerType;
}

/** How long a press rests outside the selection before the selection goes, and before a finger selects, in milliseconds. */
export const HOLD_MS = 450;

/** How far the mouse or the stylus moves before a press is a drag, in pixels. */
export const DRAG_DISTANCE = 6;

/** How far a pointer that waits for the hold may move and still be held, in pixels; further, it scrolls. */
export const HOLD_SLOP = 8;

/** A stretch of time in ticks, [start, end). */
export interface TickRange {
    start: number;
    end: number;
}

/** How the selection changed when the gesture ended, for the owner's history and its toast. */
export type SelectionChange = "create" | "edit" | "replace" | "clear" | "none";

/**
 * The line an edge of the selection goes to from where the pointer puts it (#521 3): the nearest of `lines` (in time order),
 * so a bar, or a beat, counts once half of it or more is covered and not under half. At exactly half it counts: the end goes
 * on to the next line and the start back to the one before. Undefined without lines.
 */
export function snapEdge(lines: readonly number[], edge: "start" | "end", target: number): number | undefined {
    let best: number | undefined;
    for (const line of lines) {
        const away = Math.abs(line - target);
        const bestAway = best === undefined ? Infinity : Math.abs(best - target);
        const onward = best === undefined || (edge === "end" ? line > best : line < best);
        if (away < bestAway || (away === bestAway && onward)) {
            best = line;
        }
    }
    return best;
}

/**
 * The selection with its `edge` moved by the pointer from `pressTick` to `tick` (no jump: the edge moves as far as the
 * pointer), to the line it snaps to among `lines` (the barlines, or the beat lines while selecting by beats, in time order;
 * snapEdge), never onto or past the other edge.
 */
export function editedRange(selection: TickRange, edge: "start" | "end", pressTick: number, tick: number, lines: readonly number[]): TickRange {
    const target = selection[edge] + tick - pressTick;
    const allowed = lines.filter((line) => (edge === "start" ? line < selection.end : line > selection.start));
    const nearest = snapEdge(allowed, edge, target);
    if (nearest === undefined) {
        return selection;
    }
    return edge === "start" ? { start: nearest, end: selection.end } : { start: selection.start, end: nearest };
}

/**
 * The selection extended from inside it (#582 item 9): `baseline`, the selection the gesture began with, never shrinks; the
 * pointer at `tick` past one of its edges takes that edge out to the line it snaps to among `lines` (snapEdge: a beat or a
 * bar counts once half of it is covered), and back over the baseline the extension goes again, so the pointer can go either
 * way and change its mind until it is let go.
 */
export function extendedRange(baseline: TickRange, tick: number, lines: readonly number[]): TickRange {
    const start = tick < baseline.start ? snapEdge(lines.filter((line) => line <= baseline.start), "start", tick) : undefined;
    const end = tick > baseline.end ? snapEdge(lines.filter((line) => line >= baseline.end), "end", tick) : undefined;
    return { start: start ?? baseline.start, end: end ?? baseline.end };
}

/** A name for a gesture, unique across the web views of one app (the score and the roll on the iPad are two). */
const REALM = Math.random().toString(36).slice(2, 8);
let gestures = 0;

/** A new gesture's name: every change of the selection one gesture makes carries it, so the owner keeps them as one step. */
export function nextGestureId(): string {
    gestures += 1;
    return `${REALM}-${gestures}`;
}
