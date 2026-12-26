// Draws the falling notes (canvas B-08, B-08b) on three canvases, so that a frame while the sound goes on draws the lanes
// alone: the ground (the black keys' columns, the lines between octaves, the keyboard at rest) is drawn again only for
// another size, other keys or another theme, and the keys' marks with the sound's line only when they change
// (docs/performance.md). Every colour and measure is the palette's (roll-palette.ts).

import type { KeyBox, KeyLayout } from "./fall-keys.js";
import type { FallScene, Lane } from "./fall-scene.js";
import { placeNames, placeNumbers } from "./fall-scene.js";
import { HAND_LEFT } from "./roll-model.js";
import { measures, palette, prepare } from "./roll-palette.js";

/** The view's size, the line of the sound and the keys. */
export interface FallLayout {
    width: number;
    height: number;
    line: number;
    keys: KeyLayout;
}

/** A key marked: by the hands whose lanes touch it, or by the musician's finger alone. */
export interface KeyMark {
    pitch: number;
    left: boolean;
    right: boolean;
}

/** A black key's length as a share of a white one's (canvas B-08: 53.4 of 84). */
const BLACK_LENGTH = 0.636;
/** The keys' room over them, under the line, and under them (canvas B-08: 2 and 6 of the keyboard's 92). */
const KEYS_TOP = 2;
const KEYS_FOOT = 6;
const C = 0;
/** A bar's number stands this much over its line, and never higher than this under the view's top. */
const NUMBER_LIFT = 11;
const NUMBER_TOP = 30;
/** The least from one number to the next: their type's height and a little air. */
const NUMBER_APART = 18;

/** Where the keys lie under the line, and how long the black ones are. */
export function keysAt(layout: FallLayout): { top: number; length: number; black: number } {
    const top = layout.line + KEYS_TOP;
    const length = Math.max(0, layout.height - KEYS_FOOT - top);
    return { top, length, black: length * BLACK_LENGTH };
}

export class FallPainter {
    readonly ground = document.createElement("canvas");
    readonly lanes = document.createElement("canvas");
    readonly marks = document.createElement("canvas");

    drawGround(layout: FallLayout, keyC: string): void {
        const { width, height, line, keys } = layout;
        const context = prepare(this.ground, width, height);
        context.fillStyle = palette.paper;
        context.fillRect(0, 0, width, height);
        context.fillStyle = palette.ground;
        for (const key of keys.boxes.filter((box) => box.black)) {
            context.fillRect(key.left, 0, key.width, line);
        }
        context.fillStyle = palette.hair;
        for (const key of keys.boxes.filter((box) => box.pitch % 12 === 0 || box.pitch % 12 === 5)) {
            context.fillRect(Math.round(key.left), 0, 1, line);
        }
        context.fillRect(Math.round(keys.right), 0, 1, line);
        context.fillStyle = palette.barLine;
        context.fillRect(0, line, width, height - line);
        drawKeys(context, layout, keys.boxes, (key) => key.black ? palette.keyBlack : palette.keyWhite);
        context.font = palette.numberFont;
        context.fillStyle = palette.keyName;
        context.textAlign = "center";
        context.textBaseline = "alphabetic";
        if (context.measureText(keyC).width <= keys.white) {
            const at = keysAt(layout);
            for (const key of keys.boxes.filter((box) => box.pitch % 12 === C)) {
                context.fillText(keyC, keys.centre(key.pitch), at.top + at.length - KEYS_FOOT);
            }
        }
    }

    /** The lanes with their bars' lines and numbers, and `names` beside them once a white key is wide enough for one. */
    drawLanes(layout: FallLayout, scene: FallScene, names: ReadonlyMap<string, string>): void {
        const { width, line, keys } = layout;
        const context = prepare(this.lanes, width, line);
        context.clearRect(0, 0, width, line);
        context.font = palette.numberFont;
        context.textAlign = "right";
        context.textBaseline = "middle";
        context.fillStyle = palette.barLine;
        for (const bar of scene.bars) {
            context.fillRect(keys.left, Math.round(bar.y), keys.right - keys.left, 1);
        }
        context.fillStyle = palette.muted;
        for (const { number, y } of placeNumbers(scene.bars, { lift: NUMBER_LIFT, top: NUMBER_TOP, apart: NUMBER_APART })) {
            context.fillText(String(number), keys.left - measures.laneNameGap, y);
        }
        for (const lane of scene.lanes) {
            drawLane(context, lane);
        }
        if (keys.white > measures.laneNameKey) {
            drawNames(context, layout, scene, names);
        }
    }

    /** The keys marked and the sound's line over the keys' upper edge, thicker while the musician leads it (`held`). */
    drawMarks(layout: FallLayout, marks: readonly KeyMark[], held: boolean): void {
        const { width, height, line, keys } = layout;
        const context = prepare(this.marks, width, height);
        context.clearRect(0, 0, width, height);
        const marked = new Map(marks.map((mark) => [mark.pitch, mark]));
        // A white key marked is drawn over its neighbours' edges, so the black ones beside it are drawn again over it.
        const beside = keys.boxes.filter((key) => marked.has(key.pitch) || (key.black && (marked.has(key.pitch - 1) || marked.has(key.pitch + 1))));
        drawKeys(context, layout, beside, (key) => marked.has(key.pitch) ? palette.keyDown : palette.keyBlack, (key) => marked.has(key.pitch));
        for (const key of beside) {
            const mark = marked.get(key.pitch);
            if (mark !== undefined) {
                drawDash(context, layout, key, mark);
            }
        }
        const thick = held ? measures.soundLineHeld : measures.soundLine;
        context.fillStyle = palette.playhead;
        context.fillRect(0, line - thick / 2, width, thick);
        context.beginPath();
        context.moveTo(width - measures.headHeight, line);
        context.lineTo(width, line - measures.headWidth / 2);
        context.lineTo(width, line + measures.headWidth / 2);
        context.fill();
    }
}

/** Keys as they lie, the white ones first; `down` ones in the marked key's border. */
function drawKeys(context: CanvasRenderingContext2D, layout: FallLayout, boxes: readonly KeyBox[], fill: (key: KeyBox) => string, down: (key: KeyBox) => boolean = () => false): void {
    const at = keysAt(layout);
    for (const key of [...boxes.filter((box) => !box.black), ...boxes.filter((box) => box.black)]) {
        const pressed = down(key);
        const border = pressed ? measures.keyDownBorder : key.black ? 0 : 1;
        context.fillStyle = fill(key);
        context.strokeStyle = pressed ? palette.keyDownBorder : palette.keyBorder;
        context.lineWidth = border;
        context.beginPath();
        context.roundRect(key.left + border / 2, at.top + border / 2, key.width - border, (key.black ? at.black : at.length) - border, measures.laneRadius);
        context.fill();
        if (border > 0) {
            context.stroke();
        }
    }
}

/** The dash of the hand at a marked key's lower edge, both hands' side by side; none for a key the musician presses. */
function drawDash(context: CanvasRenderingContext2D, layout: FallLayout, key: KeyBox, mark: KeyMark): void {
    const at = keysAt(layout);
    const inset = Math.min(KEYS_FOOT, key.width / 5);
    const y = at.top + (key.black ? at.black : at.length) - KEYS_FOOT - measures.keyDash;
    const hands = [...(mark.left ? [palette.keyLeft] : []), ...(mark.right ? [palette.keyRight] : [])];
    const width = (key.width - inset * 2) / hands.length;
    hands.forEach((colour, index) => {
        context.fillStyle = colour;
        context.beginPath();
        context.roundRect(key.left + inset + width * index, y, width, measures.keyDash, measures.keyDash / 2);
        context.fill();
    });
}

/** The notes' names beside their lanes, each in an outline of the paper that keeps it off the lines behind it. */
function drawNames(context: CanvasRenderingContext2D, { width, line, keys }: FallLayout, scene: FallScene, names: ReadonlyMap<string, string>): void {
    context.font = palette.nameFont;
    context.fillStyle = palette.ink;
    context.strokeStyle = palette.paper;
    context.lineWidth = measures.laneNameOutline;
    context.lineJoin = "round";
    context.textAlign = "left";
    context.textBaseline = "alphabetic";
    const room = {
        left: keys.left, right: width, line, gap: measures.laneNameGap, height: measures.fitMargin,
        width: (text: string) => context.measureText(text).width,
    };
    for (const name of placeNames(scene.lanes, names, room)) {
        context.strokeText(name.text, name.x, name.y - KEYS_TOP);
        context.fillText(name.text, name.x, name.y - KEYS_TOP);
    }
}

/** A lane in its hand's colour, in an outline of the paper that keeps it apart from the next key's; the left hand's with a line along it. */
function drawLane(context: CanvasRenderingContext2D, lane: Lane): void {
    const left = lane.note.hand === HAND_LEFT;
    const height = lane.bottom - lane.top;
    context.fillStyle = left ? palette.left : palette.right;
    context.strokeStyle = palette.paper;
    context.lineWidth = 1;
    context.beginPath();
    context.roundRect(lane.left, lane.top, lane.width, height, Math.min(measures.laneRadius, height / 2));
    context.fill();
    context.stroke();
    if (left) {
        const inset = Math.min(measures.laneRadius, height / 4);
        context.fillStyle = palette.leftMark;
        context.fillRect(lane.left + (lane.width - measures.laneMark) / 2, lane.top + inset, measures.laneMark, height - inset * 2);
    }
}
