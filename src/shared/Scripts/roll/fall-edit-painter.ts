// Draws what «Править ноты руками» adds to the falling notes (canvas B-31): the lanes as they were written, dashed; a rim
// round each changed by hand; round the one chosen a frame with a handle at either end, and beside it what it is and
// what was written. The lanes themselves are fall-painter.ts's.

import type { LaneEdit } from "./fall-edit.js";
import type { Lane } from "./fall-scene.js";
import { measures, palette } from "./roll-palette.js";

/** The rim of a lane changed by hand: from the lane, its corners (canvas B-31: 34.9 round 26.9, 7). */
const RIM = { away: 4, radius: 7 };
/** The corners of the lane as written (canvas B-31). */
const GHOST = { radius: 4 };
/** The frame of the lane chosen and its handles (canvas B-31: 42.9 round 26.9, 10, 2.5; circles 6.5 in a rim of 2). */
const FRAME = { away: 8, radius: 10, line: 2.5 };
const HANDLE = { radius: 6.5, rim: 2 };
/** The plate beside the lane chosen (canvas B-31: 34 high, 12 at its sides, 8 between its words, corners 9, 12 from the frame). */
const PLATE = { height: 34, side: 12, between: 8, radius: 9, away: 12, edge: 4, line: 1 };

/** What the note was, by the notes changed; undefined for one that is not, null for one added. */
export type WasOf = ReadonlyMap<string, LaneEdit["changed"][number]["was"]>;

/** Under the lanes: where the notes changed were written. */
export function drawWritten(context: CanvasRenderingContext2D, ghosts: readonly Lane[]): void {
    context.save();
    context.globalAlpha = measures.editGhostFaint;
    context.setLineDash([measures.editGhostDash, measures.editGhostDash]);
    context.strokeStyle = palette.ink;
    context.lineWidth = measures.editGhostLine;
    for (const { left, top, width, bottom } of ghosts) {
        outline(context, { left, top, width, bottom }, 0, GHOST.radius);
    }
    context.restore();
}

/** Over the lanes: the rims, and the frame of the one chosen. */
export function drawEdited(context: CanvasRenderingContext2D, lanes: readonly Lane[], was: WasOf, selected: string | null): void {
    context.strokeStyle = palette.ink;
    context.lineWidth = measures.editRimLine;
    for (const lane of lanes.filter((each) => was.has(each.note.id))) {
        outline(context, lane, RIM.away, RIM.radius);
    }
    for (const lane of lanes.filter((each) => each.note.id === selected)) {
        context.strokeStyle = palette.brass;
        context.lineWidth = FRAME.line;
        outline(context, lane, FRAME.away, FRAME.radius);
        for (const y of [lane.top - FRAME.away, lane.bottom + FRAME.away]) {
            context.beginPath();
            context.arc(lane.left + lane.width / 2, y, HANDLE.radius, 0, 2 * Math.PI);
            context.fillStyle = palette.left;
            context.fill();
            context.strokeStyle = palette.paper;
            context.lineWidth = HANDLE.rim;
            context.stroke();
        }
    }
}

/** The plate of the lane chosen: its name, and after `written` the name of the note written where that is another; at its left, or its right where there is no room, inside the view. */
export function drawPlate(context: CanvasRenderingContext2D, view: { width: number; line: number }, lane: Lane, was: { name: string } | null | undefined, written: string): void {
    const before = was && was.name !== lane.note.name ? `${written} ${was.name}` : "";
    context.font = palette.plateFont;
    const own = context.measureText(lane.note.name).width;
    context.font = palette.plateQuietFont;
    const width = own + (before === "" ? 0 : PLATE.between + context.measureText(before).width) + 2 * PLATE.side;
    const away = FRAME.away + PLATE.away;
    const beside = lane.left - away - width;
    const left = beside >= PLATE.edge ? beside : Math.min(lane.left + lane.width + away, view.width - PLATE.edge - width);
    const top = Math.min(Math.max((lane.top + lane.bottom - PLATE.height) / 2, PLATE.edge), view.line - PLATE.height - PLATE.edge);
    context.save();
    context.shadowColor = palette.plateShadow;
    context.shadowBlur = PLATE.side;
    context.shadowOffsetY = PLATE.edge;
    context.fillStyle = palette.paper;
    context.beginPath();
    context.roundRect(left, top, width, PLATE.height, PLATE.radius);
    context.fill();
    context.restore();
    // In the dark theme the shadow is not seen.
    context.strokeStyle = palette.line;
    context.lineWidth = PLATE.line;
    context.stroke();
    context.textAlign = "left";
    context.textBaseline = "middle";
    const middle = top + PLATE.height / 2;
    context.font = palette.plateFont;
    context.fillStyle = palette.ink;
    context.fillText(lane.note.name, left + PLATE.side, middle);
    context.font = palette.plateQuietFont;
    context.fillStyle = palette.muted;
    context.fillText(before, left + PLATE.side + own + PLATE.between, middle);
}

function outline(context: CanvasRenderingContext2D, { left, top, width, bottom }: Pick<Lane, "left" | "top" | "width" | "bottom">, away: number, radius: number): void {
    context.beginPath();
    context.roundRect(left - away, top - away, width + 2 * away, bottom - top + 2 * away, radius);
    context.stroke();
}
