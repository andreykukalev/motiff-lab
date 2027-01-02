// Draws the falling notes (canvas IN-05 to IN-08) on three canvases, so that a frame while the sound goes on draws the lanes
// alone: the ground (the black keys' columns, the keyboard at rest) is drawn again only for
// another size, other keys or another theme, and the keys' marks with the sound's line only when they change
// (docs/performance.md). Every colour and measure is the palette's (roll-palette.ts).

import type { KeyBox, KeyLayout } from "./fall-keys.js";
import { drawEdited, drawPlate, drawWritten, type WasOf } from "./fall-edit-painter.js";
import type { FallScene, Lane } from "./fall-scene.js";
import { type FallBar, placeNames, placeNumbers } from "./fall-scene.js";
import { HAND_LEFT } from "./roll-model.js";
import { measures, palette, prepare } from "./roll-palette.js";

/** The view's size, the line of the sound and the keys. */
export interface FallLayout {
    width: number;
    height: number;
    line: number;
    /** From the line of the sound to the keys (`size.fall-key-gap`). */
    keyGap: number;
    keys: KeyLayout;
}

/** The notes being changed by hand, as they are drawn. */
export interface EditedLanes {
    /** Where the notes changed were written. */
    ghosts: readonly Lane[];
    was: WasOf;
    selected: string | null;
    /** The word before the name of the note written. */
    written: string;
}

/** A black key's length as a share of a white one's (canvas IN-05: 59.2 of 99). */
const BLACK_LENGTH = 0.6;
/** The line between two white keys, which lie side by side down to the view's foot (canvas IN-05 to IN-11). */
const KEYS_APART = 1;
/** A bar's number stands this much over its line, and never higher than this under the view's top. */
const NUMBER_LIFT = 13;
const NUMBER_TOP = 30;
/** The ground under a number, the paper's: its height, from the view's edge and round the digits; no less from one to the next. */
const NUMBER_GROUND = { height: 20, edge: 6, inset: 4, radius: 5 };
/** The rim of paper round a name beside its lane, both sides of the letters together (canvas IN-11: 4). */
const NAME_RIM = 4;
/** The lines of a bar and of a step. */
const BAR_LINE = 2;
const THIN_LINE = 1;
/** The lines of a step finer than an eighth (canvas B-31). */
const STEP_DASH = [2, 5];

/** Where the keys lie under the line, and how long the black ones are. */
export function keysAt(layout: FallLayout): { top: number; length: number; black: number } {
    const top = layout.line + layout.keyGap;
    const length = Math.max(0, layout.height - top);
    return { top, length, black: length * BLACK_LENGTH };
}

export class FallPainter {
    readonly ground = document.createElement("canvas");
    readonly lanes = document.createElement("canvas");
    readonly marks = document.createElement("canvas");

    drawGround(layout: FallLayout): void {
        const { width, height, line, keys } = layout;
        const context = prepare(this.ground, width, height);
        context.fillStyle = palette.paper;
        context.fillRect(0, 0, width, height);
        context.fillStyle = palette.ground;
        for (const key of keys.boxes.filter((box) => box.black)) {
            context.fillRect(key.left, 0, key.width, line);
        }
        context.fillStyle = palette.line;
        context.fillRect(0, line, width, height - line);
        drawKeys(context, layout, keys.boxes, (key) => key.black ? palette.keyBlack : palette.keyWhite);
    }

    /** The lanes of a moment, with their notes' names where `named`, and what is `edited` of them by hand. */
    drawLanes(layout: FallLayout, scene: FallScene, named: boolean, edited: EditedLanes | null): void {
        const { width, line } = layout;
        const context = prepare(this.lanes, width, line);
        context.clearRect(0, 0, width, line);
        if (edited !== null) {
            drawSteps(context, width, scene);
        }
        context.fillStyle = palette.barLine;
        for (const bar of scene.bars) {
            context.fillRect(0, Math.round(bar.y) - BAR_LINE / 2, width, BAR_LINE);
        }
        drawWritten(context, edited?.ghosts ?? []);
        for (const lane of scene.lanes) {
            drawLane(context, lane);
        }
        if (named) {
            drawNames(context, layout, scene.lanes);
        }
        drawNumbers(context, width, scene.bars);
        if (edited !== null) {
            drawEdited(context, scene.lanes, edited.was, edited.selected);
            const chosen = scene.lanes.find((lane) => lane.note.id === edited.selected);
            if (chosen !== undefined) {
                drawPlate(context, layout, chosen, edited.was.get(chosen.note.id), edited.written);
            }
        }
    }

    /** The keys marked and the sound's line over the keys' upper edge, thicker while the musician leads it (`held`), no cursor while that is out of sight (`away`). */
    drawMarks(layout: FallLayout, marked: ReadonlySet<number>, { held, away }: { held: boolean; away: boolean }): void {
        const { width, height, line, keys } = layout;
        const context = prepare(this.marks, width, height);
        context.clearRect(0, 0, width, height);
        // A white key marked is drawn over the black ones beside it, so they are drawn again over it.
        const beside = keys.boxes.filter((key) => marked.has(key.pitch) || (key.black && (marked.has(key.pitch - 1) || marked.has(key.pitch + 1))));
        drawKeys(context, layout, beside, (key) => marked.has(key.pitch) ? palette.keyOn : palette.keyBlack);
        const thick = held ? measures.soundLineHeld : measures.soundLine;
        context.fillStyle = away ? palette.barLine : palette.playhead;
        context.fillRect(0, line - thick / 2, width, thick);
        context.beginPath();
        context.moveTo(width - measures.headHeight, line);
        context.lineTo(width, line - measures.headWidth / 2);
        context.lineTo(width, line + measures.headWidth / 2);
        context.fill();
    }
}

/** The lines of the step the notes are changed by; while they are only played the bars alone have lines (canvas IN-05 to IN-11). */
function drawSteps(context: CanvasRenderingContext2D, width: number, { eighths, steps }: FallScene): void {
    context.fillStyle = palette.line;
    for (const y of eighths) {
        context.fillRect(0, Math.round(y), width, THIN_LINE);
    }
    if (steps.length === 0) {
        return;
    }
    context.save();
    context.setLineDash(STEP_DASH);
    context.strokeStyle = palette.line;
    context.lineWidth = THIN_LINE;
    context.beginPath();
    for (const y of steps) {
        context.moveTo(0, Math.round(y) + THIN_LINE / 2);
        context.lineTo(width, Math.round(y) + THIN_LINE / 2);
    }
    context.stroke();
    context.restore();
}

/** Keys as they lie, the white ones first. */
function drawKeys(context: CanvasRenderingContext2D, layout: FallLayout, boxes: readonly KeyBox[], fill: (key: KeyBox) => string): void {
    const at = keysAt(layout);
    for (const key of [...boxes.filter((box) => !box.black), ...boxes.filter((box) => box.black)]) {
        const apart = key.black ? 0 : KEYS_APART;
        context.fillStyle = fill(key);
        context.beginPath();
        context.roundRect(key.left + apart / 2, at.top, key.width - apart, key.black ? at.black : at.length, key.black ? measures.keyRadius : 0);
        context.fill();
    }
}

/** The names inside the lanes in the paper's colour, those beside them in the hand's on a rim of paper. */
function drawNames(context: CanvasRenderingContext2D, { width: right, line }: FallLayout, lanes: readonly Lane[]): void {
    const widthIn = (font: string) => (text: string): number => {
        context.font = font;
        return context.measureText(text).width;
    };
    const names = placeNames(lanes, {
        right, line, gap: measures.laneNameGap, height: measures.fitMargin,
        inside: widthIn(palette.nameFont), beside: widthIn(palette.nameBesideFont),
    });
    context.textAlign = "left";
    context.textBaseline = "alphabetic";
    context.strokeStyle = palette.paper;
    context.lineWidth = NAME_RIM;
    context.lineJoin = "round";
    for (const { text, x, y, inside, hand } of names) {
        context.font = inside ? palette.nameFont : palette.nameBesideFont;
        if (inside) {
            context.fillStyle = palette.onLane;
        } else {
            context.strokeText(text, x, y);
            context.fillStyle = hand === HAND_LEFT ? palette.leftText : palette.ink;
        }
        context.fillText(text, x, y);
    }
}

/** The bars' numbers at both edges, on the paper's ground so that a lane under them does not take them. */
function drawNumbers(context: CanvasRenderingContext2D, width: number, bars: readonly FallBar[]): void {
    const { height, edge, inset, radius } = NUMBER_GROUND;
    context.font = palette.numberFont;
    context.textAlign = "center";
    context.textBaseline = "middle";
    for (const { number, y } of placeNumbers(bars, { lift: NUMBER_LIFT, top: NUMBER_TOP, apart: height })) {
        const text = String(number);
        const across = context.measureText(text).width + inset * 2;
        for (const left of [edge, width - edge - across]) {
            context.fillStyle = palette.paper;
            context.beginPath();
            context.roundRect(left, y - height / 2, across, height, radius);
            context.fill();
            context.fillStyle = palette.muted;
            context.fillText(text, left + across / 2, y);
        }
    }
}

/** A lane in its hand's colour, in an outline of the paper that keeps it apart from the next key's. */
function drawLane(context: CanvasRenderingContext2D, lane: Lane): void {
    const height = lane.bottom - lane.top;
    context.fillStyle = lane.note.hand === HAND_LEFT ? palette.left : palette.right;
    context.strokeStyle = palette.paper;
    context.lineWidth = THIN_LINE;
    context.beginPath();
    context.roundRect(lane.left, lane.top, lane.width, height, Math.min(measures.laneRadius, height / 2));
    context.fill();
    context.stroke();
}
