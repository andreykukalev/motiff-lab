// The rhythm of two hands (behavior.md, part 9; canvas IN-10, IN-50; kit rules, «Падающие ноты»): what stands in the falling
// notes' place on the tab «Ритм двух рук». One pair of lines, the right hand's ink over the left one's brass, runs from right
// to left past the line of the sound, which stands still; the beats' numbers are between the two and a bridge where the hands
// strike together. It is the written notes shown another way, no analysis: every stroke, beat and meeting comes from
// music-core (`rhythm.hands`), and this only draws them. The moment at the line is the falling notes' own (sound-line.ts),
// so the two never differ, and a finger leads it here as there. What stands where is rhythm-layout.ts, how much is in view
// rhythm-zoom.ts. Frames are drawn only while something moves (docs/performance.md).

import { ShortPress, tapSlop } from "../score/short-press.js";
import { ScaleGlide } from "./fall-glide.js";
import { FallInput, type Hears, type LaneTarget, listen, type Pointer } from "./fall-input.js";
import type { ZoomReport, ZoomStep } from "./fall-zoom.js";
import type { HandsRhythm, PlacedStroke, RhythmScene } from "./rhythm-layout.js";
import { lineAt, rhythmScene } from "./rhythm-layout.js";
import { RhythmPast } from "./rhythm-past.js";
import { RhythmZoom } from "./rhythm-zoom.js";
import { measures, palette, prepare, readPalette } from "./roll-palette.js";
import type { SoundLine } from "./sound-line.js";

/** What the strip tells its host: the tick a tap names, the empty paper touched (kit rules, «Скрыть панели»), and its scale. */
export interface RhythmHost {
    seek(tick: number): void;
    paper(): void;
    zoom(report: ZoomReport): void;
}

/** The strip's words: what a screen reader says of it, and the hands' names before their lines. */
export interface RhythmWords {
    strip: string;
    right: string;
    left: string;
}

/** The strip's size, the line of the sound across it, and the middle and height of the hands' strokes. */
interface StripLayout {
    width: number;
    height: number;
    line: number;
    right: number;
    left: number;
    stroke: number;
}

/** The strip in the roll's page, shown in place of the lanes while it has a rhythm. */
export class RollRhythm implements LaneTarget {
    private readonly canvas = document.createElement("canvas");
    private data: HandsRhythm | null = null;
    private words: RhythmWords = { strip: "", right: "", left: "" };
    private layout: StripLayout | null = null;
    private readonly zoom = new RhythmZoom();
    private readonly past = new RhythmPast();
    private readonly rescale = new ScaleGlide();
    private readonly input = new FallInput(this);
    private readonly press = new ShortPress(tapSlop);
    /** The scale last told, so that it is again only when it changes. */
    private told = "";
    private frame = 0;

    /** `host` is where the strip stands, `tells` is told what the musician does on it, `sound` is the moment at the line. */
    constructor(private readonly host: HTMLElement, private readonly tells: RhythmHost, private readonly sound: SoundLine) {
        this.canvas.className = "roll-rhythm";
        this.canvas.hidden = true;
        this.canvas.setAttribute("role", "img");
        host.append(this.canvas);
        this.press.follow(this.canvas);
        listen(this.canvas, alongTheLanes(this.input));
        new ResizeObserver(() => this.arrange()).observe(host);
    }

    /** Whether the strip shows a rhythm. */
    get shown(): boolean {
        return this.data !== null;
    }

    /** Shows a stretch's rhythm, or (null) takes the strip away. */
    show(data: HandsRhythm | null, words: RhythmWords = this.words): void {
        if (data === null) {
            this.input.cancel();
            this.told = "";
        }
        this.data = data;
        this.words = words;
        this.canvas.hidden = data === null;
        this.canvas.setAttribute("aria-label", words.strip);
        this.arrange();
    }

    /** The panel has closed: its next opening begins with the opening's scale. */
    closed(): void {
        this.zoom.open();
    }

    step(step: ZoomStep): void {
        this.zoom.step(step);
        this.rescale.end();
        this.arrange();
    }

    /** The strip laid out anew: its rhythm, size, scale or colours changed. */
    arrange(): void {
        const { data } = this;
        const width = this.host.clientWidth;
        const height = this.host.clientHeight;
        if (data === null || width === 0 || height === 0) {
            this.layout = null;
            return;
        }
        readPalette(this.host);
        const line = lineAt(width);
        this.layout = {
            width, height, line, right: height * RIGHT_AT, left: height * LEFT_AT,
            stroke: Math.min(measures.rhythmRow, height * STROKE_MOST),
        };
        const barTicks = Math.max(1, ...data.bars.map((bar) => bar.end - bar.onset));
        this.zoom.fit({ barTicks, width: width - line, touch: measures.touch });
        this.draw();
        const report = this.zoom.report();
        const told = JSON.stringify(report);
        if (told !== this.told) {
            this.told = told;
            this.tells.zoom(report);
        }
    }

    /** The moment at the line may be another one: drawn with the next frame. */
    wake(): void {
        if (this.frame === 0 && this.layout !== null) {
            this.frame = requestAnimationFrame(() => {
                this.frame = 0;
                this.draw();
            });
        }
    }

    // MARK: LaneTarget, what the fingers do; the lanes' «down» is to the left here (`alongTheLanes`)

    readonly range = { low: 0, high: 0 };
    readonly white = 1;

    /** The scale shown now: the zoom's, or on the way to it. */
    get scale(): number {
        return this.rescale.scale(this.zoom.scale);
    }

    get slop(): number {
        return measures.drag;
    }

    onKeys(): boolean {
        return false;
    }

    keyAt(): undefined {
        return undefined;
    }

    key(): void {}

    grab(pointer: number): void {
        this.sound.grab(pointer);
    }

    lead(pointer: number, onward: number): void {
        if (this.scale > 0) {
            this.sound.lead(pointer, onward / this.scale);
            this.wake();
        }
    }

    release(pointer: number): void {
        this.sound.release(pointer);
        this.wake();
    }

    /** As on the lanes: a tap on a stroke brings its start to the line, one beside them all or on the hands' names is the empty paper's. */
    tap(y: number, back: number): void {
        const { layout } = this;
        const scene = this.scene();
        if (layout === null || scene === null) {
            return;
        }
        const named = -back < namesWidth(this.canvas.getContext("2d")!, layout, this.words);
        const stroke = named ? undefined : strokeNear(scene, layout, -back, y);
        if (stroke === undefined) {
            if (this.press.wasTap()) {
                this.tells.paper();
            }
        } else if (this.sound.stretch.holds(stroke.onset)) {
            this.sound.glideTo(stroke.start);
            this.tells.seek(stroke.onset);
            this.wake();
        }
    }

    pinchTime(scale: number): void {
        this.zoom.scaleTo(scale);
        this.rescale.end();
        this.arrange();
    }

    pinchKeys(): void {}

    pinched(): void {
        const from = this.scale;
        this.zoom.settle();
        this.rescale.begin(from, this.zoom.scale);
        this.arrange();
    }

    // MARK: Drawing

    private scene(): RhythmScene | null {
        const { data, layout } = this;
        const tick = this.sound.tick();
        const course = this.sound.course(tick);
        return data && layout && course && rhythmScene(data, this.past.follow(course, tick), { tick, line: layout.line, scale: this.scale, width: layout.width });
    }

    private draw(): void {
        const { layout } = this;
        if (layout === null) {
            return;
        }
        const scene = this.scene();
        const context = prepare(this.canvas, layout.width, layout.height);
        context.clearRect(0, 0, layout.width, layout.height);
        if (scene !== null) {
            drawGrid(context, layout, scene);
            drawStrokes(context, layout, scene);
        }
        drawNames(context, layout, this.words);
        drawLine(context, layout, this.sound);
        if (this.sound.moves || this.rescale.runs()) {
            this.wake();
        }
    }
}

/** The strip's pointers as the lanes' input reads them: time runs up the lanes and to the right here, so «down» is to the left. */
function alongTheLanes(input: FallInput): Hears {
    const turned = ({ id, x, y }: Pointer): Pointer => ({ id, x: y, y: -x });
    return {
        down: (pointer) => input.down(turned(pointer)),
        move: (pointer) => input.move(turned(pointer)),
        up: (pointer, cancelled) => input.up(turned(pointer), cancelled),
    };
}

// MARK: Where it stands, and its drawing (canvas IN-10, IN-50)

/** The middle of each hand's strokes, and the most a stroke takes, as shares of the strip's height. */
const RIGHT_AT = 0.33;
const LEFT_AT = 0.72;
const STROKE_MOST = 0.3;
/** From one stroke to the next, half of it on each side, and the narrowest one. */
const STROKE_APART = 3;
const STROKE_LEAST = 2;
/** A bridge reaches so far into both hands' strokes. */
const BRIDGE_INTO = 16;
const BRIDGE_RADIUS = 3;
/** A bar's line: its width, from the top and from the foot; the line of the sound goes this much farther. */
const BAR_LINE = { width: 1.5, top: 30, foot: 10 };
const SOUND_PAST = 2;
/** A number's baseline over the bars, and from its line; the words of an incomplete bar after it; a beat's from its own line, past a bridge on the first. */
const NUMBER = { top: 22, aside: 8, after: 6, beat: 6, pastBridge: 14 };

/** The stroke at a point, or the nearest no farther than the lanes' reach from it. */
function strokeNear(scene: RhythmScene, layout: StripLayout, x: number, y: number): PlacedStroke | undefined {
    const near = (["right", "left"] as const).flatMap((hand) => scene[hand].map((stroke) => ({
        stroke,
        away: Math.hypot(Math.max(stroke.left - x, 0, x - stroke.right), Math.max(Math.abs(y - layout[hand]) - layout.stroke / 2, 0)),
    })));
    return near.filter(({ away }) => away <= measures.laneReach).sort((a, b) => a.away - b.away)[0]?.stroke;
}

/** The bars with their numbers over the lines, and the beats' numbers between the two hands. */
function drawGrid(context: CanvasRenderingContext2D, layout: StripLayout, scene: RhythmScene): void {
    context.textAlign = "left";
    context.textBaseline = "alphabetic";
    for (const { x, number, lacking } of scene.bars) {
        context.fillStyle = palette.line;
        context.fillRect(x - BAR_LINE.width / 2, BAR_LINE.top, BAR_LINE.width, layout.height - BAR_LINE.foot - BAR_LINE.top);
        context.fillStyle = palette.muted;
        context.font = palette.numberFont;
        const past = x + NUMBER.aside + context.measureText(String(number)).width + NUMBER.after;
        context.fillText(String(number), x + NUMBER.aside, NUMBER.top);
        if (lacking !== undefined) {
            context.font = palette.beatFont;
            context.fillText(lacking, past, NUMBER.top);
        }
    }
    context.textBaseline = "middle";
    context.font = palette.beatFont;
    context.fillStyle = palette.muted;
    for (const { x, number, together } of scene.beats) {
        context.fillText(String(number), x + (together ? NUMBER.pastBridge : NUMBER.beat), (layout.right + layout.left) / 2);
    }
}

/** Each hand's strokes in its colour, and a bridge where both strike together. */
function drawStrokes(context: CanvasRenderingContext2D, layout: StripLayout, scene: RhythmScene): void {
    const box = (left: number, top: number, width: number, height: number, radius: number): void => {
        context.beginPath();
        context.roundRect(left, top, width, height, radius);
        context.fill();
    };
    for (const hand of ["right", "left"] as const) {
        context.fillStyle = palette[hand];
        for (const { left, right } of scene[hand]) {
            const width = Math.max(right - left - STROKE_APART, STROKE_LEAST);
            box(left + STROKE_APART / 2, layout[hand] - layout.stroke / 2, width, layout.stroke, Math.min(measures.rhythmStroke, width / 2));
        }
    }
    context.fillStyle = palette.ink;
    const from = layout.right + layout.stroke / 2 - BRIDGE_INTO;
    const to = layout.left - layout.stroke / 2 + BRIDGE_INTO;
    for (const x of scene.together) {
        box(x + STROKE_APART / 2, from, measures.rhythmBridge, to - from, BRIDGE_RADIUS);
    }
}

/** How much of the strip's left the hands' names cover. Sets the words' font. */
function namesWidth(context: CanvasRenderingContext2D, { line }: StripLayout, { right, left }: RhythmWords): number {
    context.font = palette.wordFont;
    return Math.min(measures.fitMargin * 2 + Math.max(context.measureText(right).width, context.measureText(left).width), line);
}

/** The hands' names at the left, on the paper's ground so that the strokes that have sounded go under them. */
function drawNames(context: CanvasRenderingContext2D, layout: StripLayout, words: RhythmWords): void {
    const edge = measures.fitMargin;
    const covered = namesWidth(context, layout, words);
    context.fillStyle = palette.paper;
    context.fillRect(0, 0, covered, layout.height);
    context.fillStyle = palette.muted;
    context.textAlign = "left";
    context.textBaseline = "middle";
    context.fillText(words.right, edge, layout.right);
    context.fillText(words.left, edge, layout.left);
}

/** The line of the sound, thicker while the musician leads it, and no cursor while that is out of sight (`away`). */
function drawLine(context: CanvasRenderingContext2D, { line, height }: StripLayout, { held, away }: SoundLine): void {
    const thick = held ? measures.soundLineHeld : measures.soundLine;
    const top = BAR_LINE.top - SOUND_PAST;
    context.fillStyle = away ? palette.barLine : palette.playhead;
    context.fillRect(line - thick / 2, top, thick, height - BAR_LINE.foot + SOUND_PAST - top);
}
