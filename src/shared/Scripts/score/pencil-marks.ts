// Pencil marks on the score (decision record 0015): what the player writes over the engraving by hand,
// as on paper. The score reflows with the window's width, so a mark is kept against the bar it was
// written in, not against the page: where in the bar it starts (a share of the bar's width) and how far
// from the bar's top staff line, with its shape in staff spaces. Laid out again, each mark goes back to
// its bar at the same size as the staves. Pure functions only; the iPad's score page (ipad-page) draws them.
//
// Marks are the player's own writing. They are never read as music: nothing here turns them into notes,
// facts or analysis.

/** A point the pen passed through, in the score's content pixels; pressure is 0 to 1, 0.5 when the device has none. */
export interface InkPoint {
    x: number;
    y: number;
    pressure: number;
}

export type MarkTool = "pen" | "highlighter";

/**
 * The four inks of the design kit (0018) and the highlighter's amber; the stylesheet gives each
 * its colour on paper. The names are the project file's (Projects/Marks.cs), so a stroke saved here is read there as it is.
 */
export type MarkColour = "graphite" | "carmine" | "forest" | "ochre" | "amber";

/** One stroke, kept against the bar it starts in. */
export interface PencilMark {
    id: string;
    tool: MarkTool;
    colour: MarkColour;
    /** The stroke's thickness in staff spaces. */
    size: number;
    /** Where the bar it starts in begins, in ticks: stable across layouts and across the as-written and generated scores. */
    bar: number;
    /**
     * Where the stroke starts: across the bar, 0 at its left edge and 1 at its right. Below 0 it starts in the left margin
     * of the bar's line and above 1 in its right margin: the bar is the line's first or last, and placeMark draws the
     * stroke from that edge of whatever line the bar is on in this layout.
     */
    u: number;
    /** Where the stroke starts: staff spaces below the bar's top staff line (negative above it). */
    v: number;
    /** The stroke's points after the first, as dx, dy (staff spaces from the first point) and pressure, three numbers each. */
    points: number[];
    /** The first point's pressure. */
    pressure: number;
    /**
     * For a stroke begun in a line's margin (version 0.4), which one: u then counts from that edge of the line the bar is
     * on, in the bar's widths. Left out for a stroke begun in its bar, and on every stroke written before 0.4, which
     * placeMark places by u below 0 or above 1 as before.
     */
    margin?: StrokeMargin;
}

/** Which margin of its line a stroke begun outside the bars is in: the project file's "margin" (Projects/Marks.cs). */
export type StrokeMargin = "left" | "right";

/** Where an engraved bar sits in the score's content pixels, measured after each layout. */
export interface BarFrame {
    /** Where the bar starts, in ticks. */
    tick: number;
    left: number;
    right: number;
    /** The top and bottom of the bar's staves and noteheads; its beams and slurs may reach further (page-whole-line.ts). */
    top: number;
    bottom: number;
    /** The bar's top staff line. */
    staffTop: number;
    /** Pixels between two staff lines. */
    space: number;
    /**
     * The line (system) the bar is on, numbered across the score, and where its first bar starts and its last ends. A
     * stroke begun in a line's margin is kept against its first or last bar and drawn from that edge of the line. Frames
     * without a line (a PDF's pages) keep every stroke against the frame itself.
     */
    line?: number;
    lineLeft?: number;
    lineRight?: number;
}

/**
 * What a saved set of marks looks like: version 2, the pencil layer's own document. The project file keeps its strokes as
 * they are, the list under "marks" → "ink" (music-core's `MarksCodec`), so the layer and the file never translate.
 * Version 1 named the colours ink, red, blue and yellow; readMarks still reads it.
 */
export interface MarksFile {
    version: 2;
    marks: PencilMark[];
}

/** Pen thickness in staff spaces: about a pencil's line at the score's size. */
export const PEN_SIZE = 0.16;

/**
 * The highlighter is about two staff spaces wide, enough to cover a note and its neighbours' heads: a band laid over the
 * notes, not a thick line (testing, 2026-11-06: at 1.1 it read as a fat beige pencil).
 */
export const HIGHLIGHTER_SIZE = 2.2;

/** The thicknesses the palette offers, thin to thick, in staff spaces; the middle one is the default. */
export const PEN_SIZES: readonly number[] = [0.1, PEN_SIZE, 0.3];

export const HIGHLIGHTER_SIZES: readonly number[] = [1.4, HIGHLIGHTER_SIZE, 3.2];

/** The thickness chosen by default: the middle of each list. */
export const DEFAULT_WIDTH = 1;

/** Points closer than this (pixels) to the last one kept add nothing to the line. */
export const MIN_POINT_DISTANCE = 0.75;

/** A press that moves less than this (pixels) is a tap: it picks a note or a bar, as a click does. */
export const TAP_DISTANCE = 6;

const DECIMALS = 1000;

const round = (value: number): number => Math.round(value * DECIMALS) / DECIMALS;

/** Distance from a point to a box; 0 inside it. */
function distanceToBox(frame: BarFrame, x: number, y: number): number {
    const dx = x < frame.left ? frame.left - x : x > frame.right ? x - frame.right : 0;
    const dy = y < frame.top ? frame.top - y : y > frame.bottom ? y - frame.bottom : 0;
    return Math.hypot(dx, dy);
}

/** The bar a point belongs to: the one it lies in, or else the nearest; the first of equals. Undefined with no bars. */
export function nearestBar(frames: readonly BarFrame[], x: number, y: number): BarFrame | undefined {
    let best: BarFrame | undefined;
    let bestDistance = Infinity;
    for (const frame of frames) {
        const distance = distanceToBox(frame, x, y);
        if (distance < bestDistance) {
            best = frame;
            bestDistance = distance;
        }
    }
    return best;
}

/**
 * The bar a stroke starting at a point is kept against: on the nearest line, the bar the point is over (the nearest bar
 * where it is over none), or, when the point is in the margin left or right of that line, the line's first or last bar,
 * so the stroke stays at the edge of the line in another layout.
 */
export function anchorBar(frames: readonly BarFrame[], x: number, y: number): BarFrame | undefined {
    return anchorAt(frames, x, y)?.frame;
}

/** The bar a point is kept against (anchorBar) and, when the point is in a line's margin, which one. */
function anchorAt(frames: readonly BarFrame[], x: number, y: number): { frame: BarFrame; margin?: StrokeMargin } | undefined {
    const nearest = nearestBar(frames, x, y);
    if (nearest === undefined || nearest.line === undefined) {
        return nearest === undefined ? undefined : { frame: nearest };
    }
    const left = x < (nearest.lineLeft ?? nearest.left);
    const right = x > (nearest.lineRight ?? nearest.right);
    if (!left && !right) {
        // Within the line but beside the nearest bar (under the line, a neighbour's notes reach nearer): the bar of that
        // line the point is over, so u stays within 0 to 1 and placeMark draws the stroke where it was written, never
        // reading it as a stroke of before 0.4 in the line's margin.
        return { frame: frames.find((frame) => frame.line === nearest.line && x >= frame.left && x <= frame.right) ?? nearest };
    }
    let edge = nearest;
    for (const frame of frames) {
        if (frame.line === nearest.line && (left ? frame.left < edge.left : frame.right > edge.right)) {
            edge = frame;
        }
    }
    return { frame: edge, margin: left ? "left" : "right" };
}

/**
 * Keeps a stroke drawn in content pixels against the bar its first point is over on the nearest line, or, begun in a
 * line's margin, against the line's first or last bar (anchorBar), saying which margin. Null with no points or no bars.
 */
export function anchorMark(
    frames: readonly BarFrame[],
    points: readonly InkPoint[],
    style: { id: string; tool: MarkTool; colour: MarkColour; size: number },
): PencilMark | null {
    const first = points[0];
    const anchor = first === undefined ? undefined : anchorAt(frames, first.x, first.y);
    const frame = anchor?.frame;
    if (first === undefined || frame === undefined || frame.space <= 0) {
        return null;
    }
    const width = frame.right - frame.left;
    const rest: number[] = [];
    for (const point of points.slice(1)) {
        rest.push(round((point.x - first.x) / frame.space), round((point.y - first.y) / frame.space), round(point.pressure));
    }
    const mark: PencilMark = {
        id: style.id,
        tool: style.tool,
        colour: style.colour,
        size: style.size,
        bar: frame.tick,
        u: width > 0 ? round((first.x - frame.left) / width) : 0,
        v: round((first.y - frame.staffTop) / frame.space),
        points: rest,
        pressure: round(first.pressure),
    };
    return anchor?.margin === undefined ? mark : { ...mark, margin: anchor.margin };
}

/**
 * Where a stroke starts across this layout: in its bar, or, for a stroke in a margin, counted from that edge of the line
 * the bar is on now, so a bar that went into the middle of a line does not put the stroke over its neighbour's notes. A
 * stroke says its margin (version 0.4); one written before says it by u below 0 or above 1. Where the bar is still at the
 * line's edge, this is exactly where any build draws it.
 */
function startX(mark: PencilMark, frame: BarFrame): number {
    const inBar = frame.left + mark.u * (frame.right - frame.left);
    const margin = mark.margin ?? (mark.u < 0 ? "left" : mark.u > 1 ? "right" : undefined);
    if (margin === "left") {
        return inBar + ((frame.lineLeft ?? frame.left) - frame.left);
    }
    if (margin === "right") {
        return inBar + ((frame.lineRight ?? frame.right) - frame.right);
    }
    return inBar;
}

/** Where a mark goes: its points in content pixels and its half-thickness. */
export interface PlacedMark {
    points: InkPoint[];
    radius: number;
}

/** Where a mark goes in this layout, in content pixels, and its thickness there; null when its bar is not engraved. */
export function placeMark(mark: PencilMark, frames: ReadonlyMap<number, BarFrame>): PlacedMark | null {
    const frame = frames.get(mark.bar);
    if (frame === undefined) {
        return null;
    }
    const x0 = startX(mark, frame);
    const y0 = frame.staffTop + mark.v * frame.space;
    const points: InkPoint[] = [{ x: x0, y: y0, pressure: mark.pressure }];
    for (let i = 0; i + 2 < mark.points.length; i += 3) {
        points.push({ x: x0 + mark.points[i] * frame.space, y: y0 + mark.points[i + 1] * frame.space, pressure: mark.points[i + 2] });
    }
    return { points, radius: (mark.size * frame.space) / 2 };
}

/** The bars by where they start, for placeMark. */
export function framesByTick(frames: readonly BarFrame[]): Map<number, BarFrame> {
    const byTick = new Map<number, BarFrame>();
    for (const frame of frames) {
        if (!byTick.has(frame.tick)) {
            byTick.set(frame.tick, frame);
        }
    }
    return byTick;
}

/** A point's half-thickness: pressure 0.5 draws the stroke's own size, a light touch thinner, a firm one thicker. */
export function radiusAt(radius: number, pressure: number, followsPressure: boolean): number {
    return followsPressure ? radius * (0.5 + Math.min(1, Math.max(0, pressure))) : radius;
}

const f = (value: number): string => (Math.round(value * 100) / 100).toString();

/**
 * The outline of a stroke as an SVG path to fill: the line's two edges, each the stroke's half-thickness
 * from the centre line, joined by round ends. A single point is a dot.
 */
export function outlinePath(points: readonly InkPoint[], radius: number, followsPressure: boolean): string {
    if (points.length === 0) {
        return "";
    }
    // Each point's half-thickness, eased with its neighbours' so a pressure change does not show as a step.
    const raw = points.map((point) => radiusAt(radius, point.pressure, followsPressure));
    const radii = raw.map((r, i) => (raw[Math.max(0, i - 1)] + 2 * r + raw[Math.min(raw.length - 1, i + 1)]) / 4);

    if (points.length === 1 || points.every((point) => point.x === points[0].x && point.y === points[0].y)) {
        const { x, y } = points[0];
        const r = radii[0];
        return `M${f(x - r)} ${f(y)}A${f(r)} ${f(r)} 0 1 0 ${f(x + r)} ${f(y)}A${f(r)} ${f(r)} 0 1 0 ${f(x - r)} ${f(y)}Z`;
    }

    const left: Array<{ x: number; y: number }> = [];
    const right: Array<{ x: number; y: number }> = [];
    for (let i = 0; i < points.length; i++) {
        const before = points[Math.max(0, i - 1)];
        const after = points[Math.min(points.length - 1, i + 1)];
        let dx = after.x - before.x;
        let dy = after.y - before.y;
        const length = Math.hypot(dx, dy);
        if (length === 0) {
            dx = 1;
            dy = 0;
        } else {
            dx /= length;
            dy /= length;
        }
        const r = radii[i];
        left.push({ x: points[i].x - dy * r, y: points[i].y + dx * r });
        right.push({ x: points[i].x + dy * r, y: points[i].y - dx * r });
    }

    const end = radii[radii.length - 1];
    const start = radii[0];
    // The round ends bulge outward: sweep 0, as y points down.
    const back = [...right].reverse();
    const last = back[0];
    const first = left[0];
    return `M${f(first.x)} ${f(first.y)}${smooth(left)}`
        + `A${f(end)} ${f(end)} 0 0 0 ${f(last.x)} ${f(last.y)}${smooth(back)}`
        + `A${f(start)} ${f(start)} 0 0 0 ${f(first.x)} ${f(first.y)}Z`;
}

/** A line through the points after the first, eased with quadratic curves through their midpoints. */
function smooth(points: ReadonlyArray<{ x: number; y: number }>): string {
    let path = "";
    for (let i = 1; i < points.length - 1; i++) {
        const mx = (points[i].x + points[i + 1].x) / 2;
        const my = (points[i].y + points[i + 1].y) / 2;
        path += `Q${f(points[i].x)} ${f(points[i].y)} ${f(mx)} ${f(my)}`;
    }
    const last = points[points.length - 1];
    return points.length > 1 ? `${path}L${f(last.x)} ${f(last.y)}` : path;
}

/** Whether a point is within reach of a stroke's centre line, its own thickness added: what the eraser takes. */
export function touches(points: readonly InkPoint[], radius: number, x: number, y: number, reach: number): boolean {
    const limit = reach + radius;
    if (points.length === 1) {
        return Math.hypot(points[0].x - x, points[0].y - y) <= limit;
    }
    for (let i = 1; i < points.length; i++) {
        if (distanceToSegment(points[i - 1], points[i], x, y) <= limit) {
            return true;
        }
    }
    return false;
}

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

/** The stroke's points with more between any two further apart than `step`, their pressure taken along the line. */
export function densify(points: readonly InkPoint[], step: number): InkPoint[] {
    const walked: InkPoint[] = points.slice(0, 1);
    for (let i = 1; i < points.length; i++) {
        const a = points[i - 1];
        const b = points[i];
        const parts = Math.ceil(Math.hypot(b.x - a.x, b.y - a.y) / step);
        for (let part = 1; part < parts; part++) {
            const t = part / parts;
            walked.push({ x: a.x + t * (b.x - a.x), y: a.y + t * (b.y - a.y), pressure: a.pressure + t * (b.pressure - a.pressure) });
        }
        walked.push(b);
    }
    return walked;
}

/**
 * What is left of a stroke after the eraser passed along `path` (the iPad, #479 item 7): the runs of its centre line
 * farther from the path than the eraser's reach and the stroke's own half-thickness, as a real eraser leaves a line in
 * pieces. The line is first walked in short steps, so a cut can fall between two of its points; a piece keeps two
 * points or more. Null when the eraser missed the stroke; an empty list when it took all of it. The iPad's PDF pages
 * split their strokes the same way (InkSplit in src/ipad/App/MotiffLab/Ink/InkGeometry.swift).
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
    const walked = densify(points, Math.max(0.5, limit / 2));
    const gone = walked.map((point) => distanceToPath(path, point.x, point.y) <= limit);
    if (!gone.includes(true)) {
        return null;
    }
    const pieces: InkPoint[][] = [];
    let run: InkPoint[] = [];
    walked.forEach((point, i) => {
        if (!gone[i]) {
            run.push(point);
            return;
        }
        if (run.length > 1) {
            pieces.push(run);
        }
        run = [];
    });
    if (run.length > 1) {
        pieces.push(run);
    }
    return pieces;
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
 * mark goes to `removed`; without `part` a mark it meets goes whole. `place` says where a mark is
 * shown, and what is left of it is kept there, as if written there. `cut` says whether this move took anything.
 */
export function rubAlong(
    rubbing: Rubbing,
    marks: readonly PencilMark[],
    points: ReadonlyArray<{ x: number; y: number }>,
    layout: { part: boolean; frames: readonly BarFrame[]; place: (mark: PencilMark) => PlacedMark | null; reach: number; newId: () => string },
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
        if (left === null) {
            continue;
        }
        cut = true;
        if (pieces.some((piece) => piece.id === mark.id)) {
            pieces = pieces.filter((piece) => piece.id !== mark.id);
        } else {
            removed.push(mark);
        }
        const runs = layout.part ? left : [];
        pieces.push(...runs.flatMap((run) => anchorMark(layout.frames, run, { ...mark, id: layout.newId() }) ?? []));
    }
    return { rubbing: { removed, pieces, last: { x: last.x, y: last.y } }, cut };
}

const TOOLS: ReadonlySet<string> = new Set<MarkTool>(["pen", "highlighter"]);
const MARGINS: ReadonlySet<string> = new Set<StrokeMargin>(["left", "right"]);
const COLOURS: ReadonlySet<string> = new Set<MarkColour>(["graphite", "carmine", "forest", "ochre", "amber"]);

/** The colours of a version 1 file, by the ink nearest each. */
const VERSION_1_COLOURS: ReadonlyMap<string, MarkColour> = new Map([
    ["ink", "graphite"],
    ["red", "carmine"],
    ["blue", "forest"],
    ["yellow", "amber"],
]);

const isNumber = (value: unknown): value is number => typeof value === "number" && Number.isFinite(value);

/** The marks as saved. */
export function writeMarks(marks: readonly PencilMark[]): string {
    const file: MarksFile = { version: 2, marks: [...marks] };
    return JSON.stringify(file);
}

/** The marks in a saved file of version 1 or 2; marks that are not whole are left out, and anything unreadable gives none. */
export function readMarks(text: string | null | undefined): PencilMark[] {
    if (!text) {
        return [];
    }
    let file: unknown;
    try {
        file = JSON.parse(text);
    } catch {
        return [];
    }
    const version = (file as { version?: unknown } | null)?.version;
    const marks = (file as Partial<MarksFile> | null)?.marks;
    if ((version !== 1 && version !== 2) || !Array.isArray(marks)) {
        return [];
    }
    const colourOf = (colour: unknown): MarkColour | undefined =>
        version === 1 ? VERSION_1_COLOURS.get(colour as string) : COLOURS.has(colour as string) ? (colour as MarkColour) : undefined;
    const whole: PencilMark[] = [];
    for (const mark of marks as unknown[]) {
        const candidate = mark as Partial<PencilMark> | null;
        const colour = colourOf(candidate?.colour);
        if (typeof candidate === "object" && candidate !== null
            && typeof candidate.id === "string"
            && TOOLS.has(candidate.tool as string) && colour !== undefined
            && isNumber(candidate.size) && candidate.size > 0
            && isNumber(candidate.bar) && isNumber(candidate.u) && isNumber(candidate.v) && isNumber(candidate.pressure)
            && Array.isArray(candidate.points) && candidate.points.length % 3 === 0 && candidate.points.every(isNumber)) {
            // A margin this build does not know is left out: the stroke is then placed by u, as before 0.4.
            const { margin, ...stroke } = candidate as PencilMark;
            whole.push(MARGINS.has(margin as string) ? { ...stroke, colour, margin } : { ...stroke, colour });
        }
    }
    return whole;
}
