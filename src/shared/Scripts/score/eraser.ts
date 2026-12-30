// The eraser over the pencil marks on the score (the iPad, #479 item 7, BUG-05, #1398): what is left of a stroke where it passed,
// and one press of it while it lasts. Pure functions only; the iPad's score page (ipad-page/page-ink.ts) draws what they leave.
import { type BarFrame, type InkPoint, type PencilMark, anchorMark, type placeMark } from "./pencil-marks.js";

function distanceToSegment(a: InkPoint, b: InkPoint, x: number, y: number): number {
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    const lengthSquared = dx * dx + dy * dy;
    const t = lengthSquared === 0 ? 0 : Math.max(0, Math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / lengthSquared));
    return Math.hypot(a.x + t * dx - x, a.y + t * dy - y);
}

/** How far a point is from a line through the eraser's points, or from its one point. */
function distanceToPath(path: ReadonlyArray<{ x: number; y: number }>, x: number, y: number): number {
    if (path.length === 1) {
        return Math.hypot(path[0].x - x, path[0].y - y);
    }
    let nearest = Infinity;
    for (let i = 1; i < path.length; i++) {
        nearest = Math.min(nearest, distanceToSegment({ ...path[i - 1], pressure: 0 }, { ...path[i], pressure: 0 }, x, y));
    }
    return nearest;
}

/** The point of a stroke's line `t` of the way from `a` to `b`, its pressure too. */
function between(a: InkPoint, b: InkPoint, t: number): InkPoint {
    return { x: a.x + t * (b.x - a.x), y: a.y + t * (b.y - a.y), pressure: a.pressure + t * (b.pressure - a.pressure) };
}

/** Halvings that find an edge of the eraser between two places on a line; from a step apart, to under a hundredth of a pixel. */
const EDGE_HALVINGS = 10;

/**
 * Where the line from `a` to `b` goes under the eraser and comes out again, `under` telling what is, in order, each its last
 * place outside. The line is looked at in steps of `step`, shorter than the eraser is wide, so none is missed.
 */
function edgesBetween(a: InkPoint, b: InkPoint, step: number, under: (point: InkPoint) => boolean): InkPoint[] {
    const parts = Math.max(1, Math.ceil(Math.hypot(b.x - a.x, b.y - a.y) / step));
    const edges: InkPoint[] = [];
    let was = under(a);
    for (let part = 1; part <= parts; part++) {
        const now = under(between(a, b, part / parts));
        if (now === was) {
            continue;
        }
        let [out, inside] = now ? [part - 1, part] : [part, part - 1];
        for (let i = 0; i < EDGE_HALVINGS; i++) {
            const middle = (out + inside) / 2;
            [out, inside] = under(between(a, b, middle / parts)) ? [out, middle] : [middle, inside];
        }
        edges.push(between(a, b, out / parts));
        was = now;
    }
    return edges;
}

/** How long a line through the points is. */
function lengthOf(points: readonly InkPoint[]): number {
    return points.reduce((length, point, i) => (i === 0 ? 0 : length + Math.hypot(point.x - points[i - 1].x, point.y - points[i - 1].y)), 0);
}

/**
 * What is left of a stroke after the eraser passed along `path` (the iPad, #479 item 7, #1398): the runs of its centre line
 * farther from the path than the eraser's reach and the stroke's own half-thickness, as a real eraser leaves a line in
 * pieces. Each run keeps the stroke's own points and ends at the eraser's very edge, wherever between two points that is, so
 * its round end touches the ring and the line beside it does not change. A crumb shorter than half the line's thickness goes too.
 * Null when the eraser missed the stroke; an empty list when it took all of it. The iPad's PDF pages cut theirs by
 * the same rule (InkSplit in src/ipad/App/MotiffLab/Ink/InkGeometry.swift).
 */
export function eraseAlong(
    points: readonly InkPoint[],
    radius: number,
    path: ReadonlyArray<{ x: number; y: number }>,
    reach: number,
): InkPoint[][] | null {
    if (points.length === 0 || path.length === 0) {
        return null;
    }
    const limit = reach + radius;
    if (!boxesMeet(points, path, limit)) {
        return null;
    }
    const under = (point: InkPoint): boolean => distanceToPath(path, point.x, point.y) <= limit;
    let gone = under(points[0]);
    let met = gone;
    const runs: InkPoint[][] = gone ? [] : [[points[0]]];
    points.slice(1).forEach((point, i) => {
        for (const edge of edgesBetween(points[i], point, Math.max(0.5, limit / 4), under)) {
            if (gone) {
                runs.push([edge]);
            } else {
                runs[runs.length - 1].push(edge);
            }
            gone = !gone;
            met = true;
        }
        if (!gone) {
            runs[runs.length - 1].push(point);
        }
    });
    return met ? runs.filter((run) => run.length > 1 && lengthOf(run) > radius) : null;
}

/** Whether two sets of points' boxes come within `gap` of each other: a quick no before measuring every point. */
function boxesMeet(a: ReadonlyArray<{ x: number; y: number }>, b: ReadonlyArray<{ x: number; y: number }>, gap: number): boolean {
    const box = (points: ReadonlyArray<{ x: number; y: number }>) => {
        const edges = { left: Infinity, right: -Infinity, top: Infinity, bottom: -Infinity };
        for (const point of points) {
            edges.left = Math.min(edges.left, point.x);
            edges.right = Math.max(edges.right, point.x);
            edges.top = Math.min(edges.top, point.y);
            edges.bottom = Math.max(edges.bottom, point.y);
        }
        return edges;
    };
    const one = box(a);
    const two = box(b);
    return one.left - gap <= two.right && two.left - gap <= one.right && one.top - gap <= two.bottom && two.top - gap <= one.bottom;
}

/**
 * One press of the eraser while it lasts (the iPad, BUG-05): the eraser rubs out as it moves, not when it lifts. Each move
 * cuts what it passes over at once (eraseAlong, from where the last move left off), and the page shows the marks so
 * (rubbedMarks); when it lifts, the cut marks go and the pieces are saved as one step, which Undo takes back whole.
 */
export interface Rubbing {
    /** The saved marks it cut, whole: to take away when it lifts, and to put back on Undo. */
    readonly removed: readonly PencilMark[];
    /** What is left of them, kept against their bars again, not saved yet. */
    readonly pieces: readonly PencilMark[];
    /** Where the eraser was at its last move; null before the first. */
    readonly last: { x: number; y: number } | null;
}

/** A press of the eraser that has taken nothing yet. */
export const NO_RUBBING: Rubbing = { removed: [], pieces: [], last: null };

/** The marks without those the eraser took, and the pieces left. */
export function rubbedMarks(rubbing: Rubbing, marks: readonly PencilMark[]): PencilMark[] {
    if (rubbing.removed.length === 0 && rubbing.pieces.length === 0) {
        return [...marks];
    }
    const gone = new Set([...rubbing.removed, ...rubbing.pieces].map((mark) => mark.id));
    return [...marks.filter((mark) => !gone.has(mark.id)), ...rubbing.pieces];
}

/**
 * The eraser moved on to `points` (content pixels) from where it was: what it has cut now. A mark it cuts is replaced by
 * what is left of it, each piece in the mark's tool, ink and size; a piece cut again is replaced in turn, and only a saved
 * mark goes to `removed`. `place` says where a mark is shown; what is left of it is kept there, against the bars `framesAt` its
 * start, and `hold` is told that very place, for `place` to answer: a piece placed again from its rounded numbers would slide
 * a little at each cut, and creep under an eraser held still. `cut` says whether this move took anything.
 */
export function rubAlong(
    rubbing: Rubbing,
    marks: readonly PencilMark[],
    points: ReadonlyArray<{ x: number; y: number }>,
    layout: {
        framesAt: (start: { x: number; y: number }) => readonly BarFrame[];
        place: (mark: PencilMark) => ReturnType<typeof placeMark>;
        hold: (piece: PencilMark, place: NonNullable<ReturnType<typeof placeMark>>) => void;
        reach: number;
        newId: () => string;
    },
): { rubbing: Rubbing; cut: boolean } {
    if (points.length === 0) {
        return { rubbing, cut: false };
    }
    const path = rubbing.last === null ? [...points] : [rubbing.last, ...points];
    const last = points[points.length - 1];
    const removed = [...rubbing.removed];
    let pieces = [...rubbing.pieces];
    let cut = false;
    for (const mark of rubbedMarks(rubbing, marks)) {
        const place = layout.place(mark);
        const left = place === null ? null : eraseAlong(place.points, place.radius, path, layout.reach);
        if (place === null || left === null) {
            continue;
        }
        cut = true;
        if (pieces.some((piece) => piece.id === mark.id)) {
            pieces = pieces.filter((piece) => piece.id !== mark.id);
        } else {
            removed.push(mark);
        }
        for (const points of left) {
            const piece = anchorMark(layout.framesAt(points[0]), points, { ...mark, id: layout.newId() });
            if (piece !== null) {
                layout.hold(piece, { points, radius: place.radius });
                pieces.push(piece);
            }
        }
    }
    return { rubbing: { removed, pieces, last: { x: last.x, y: last.y } }, cut };
}
