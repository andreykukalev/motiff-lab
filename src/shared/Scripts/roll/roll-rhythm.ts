// The rhythm of two hands (behaviour, part 9; canvas IN-10, IN-50; kit rules, «Падающие ноты»): what stands in the falling
// notes' place on the tab «Ритм двух рук». Two lines, the right hand's ink over the left one's brass, the beats' numbers
// between them and a bridge where the hands strike together; the bars run in rows, as many to a row as the scale says
// (rhythm-zoom.ts), each as wide as it is long. It is the written notes shown another way, no analysis: every stroke, beat
// and meeting comes from music-core (`rhythm.hands`), and this only lays them out and draws them, with the sound's cursor
// where the player is. The strokes are laid out and drawn only when the rhythm, the width or the theme changes; the cursor
// is an element of its own over them, so the sound moving neither measures nor draws the canvas again (docs/performance.md:
// the main thread only draws), and the row the sound is in is kept in view. Where all of it
// stands is rhythm-layout.ts. Colours and measures are the page's palette (roll-palette.ts).

import type { ZoomReport, ZoomStep } from "./fall-zoom.js";
import type { HandsRhythm, RhythmLayout, RhythmMeasures, RhythmRow } from "./rhythm-layout.js";
import { barsRoom, beatsOf, endOf, lackingMeter, LINES_OUT, rhythmRows, rowHeightOf, rowOfTick, scrollToRow, tickAt, UNDER_ROW, xOfTick } from "./rhythm-layout.js";
import { RhythmZoom } from "./rhythm-zoom.js";
import { measures, palette, prepare, readPalette } from "./roll-palette.js";
import { ShortPress, tapSlop } from "../score/short-press.js";

/** What the strip tells its host: the tick a tap names, the empty paper touched (kit rules, «Скрыть панели»), and its scale. */
export interface RhythmHost {
    seek(tick: number): void;
    paper(): void;
    zoom(report: ZoomReport): void;
}

/**
 * The strip's view in the roll's page: a scroller with the strokes' canvas and the cursor over it, shown in place of
 * the lanes while it has a rhythm.
 */
export class RollRhythm {
    private readonly scroller = document.createElement("div");
    private readonly sheet = document.createElement("div");
    private readonly canvas = document.createElement("canvas");
    private readonly cursor = document.createElement("div");
    /** The hands' signs before the rows' lines, the right one's and the left one's of each. */
    private readonly hands = document.createElement("div");
    private data: HandsRhythm | null = null;
    private layout: RhythmLayout | null = null;
    private tick = 0;
    /** The stretch sounds once: its end is no repeat's. */
    private once = false;
    /** The row the cursor stands in, so the strip scrolls only when the sound comes to another. */
    private row = -1;

    private readonly zoom = new RhythmZoom();
    /** The scale last told, so that it is again only when it changes. */
    private told = "";
    private readonly press = new ShortPress(tapSlop);

    /** `host` is where the strip stands; `tells` is told what a tap on it means and how much a row holds. */
    constructor(private readonly host: HTMLElement, private readonly tells: RhythmHost) {
        this.scroller.className = "roll-rhythm";
        this.scroller.hidden = true;
        this.sheet.className = "roll-rhythm-sheet";
        this.cursor.className = "roll-rhythm-cursor";
        this.cursor.hidden = true;
        this.canvas.setAttribute("role", "img");
        this.sheet.append(this.canvas, this.hands, this.cursor);
        this.scroller.append(this.sheet);
        host.append(this.scroller);
        this.press.follow(this.scroller);
        this.scroller.addEventListener("click", (event) => this.tapped(event));
        new ResizeObserver(() => this.draw()).observe(this.scroller);
    }

    /** Whether the strip shows a rhythm. */
    get shown(): boolean {
        return this.data !== null;
    }

    /** Whether the stretch that sounds comes round again, which its end shows. */
    setOnce(once: boolean): void {
        if (once !== this.once) {
            this.once = once;
            this.draw();
        }
    }

    /** Shows a stretch's rhythm, with what a screen reader says of it, or (null) takes the strip away. */
    show(data: HandsRhythm | null, words = ""): void {
        this.data = data;
        this.scroller.hidden = data === null;
        this.canvas.setAttribute("aria-label", words);
        this.row = -1;
        this.told = "";
        this.draw();
    }

    /** A step of the scale: more or fewer bars a row, or «Авто»; the row of the sound is in view again. */
    step(step: ZoomStep): void {
        this.zoom.step(step);
        this.row = -1;
        this.draw();
    }

    /** Where the player is: the cursor alone moves, and the strip scrolls when the sound comes to another row. */
    position(tick: number): void {
        if (tick === this.tick) {
            return;
        }
        this.tick = tick;
        this.placeCursor();
    }

    /** Lays the strip out at the scroller's width and draws its strokes: when the rhythm, the size or the theme changed. */
    draw(): void {
        const data = this.data;
        const width = this.scroller.clientWidth;
        if (data === null || width <= 0) {
            this.cursor.hidden = true;
            return;
        }
        readPalette(this.host);
        const { touch, rhythmRow, rhythmBetween, rhythmOver, rhythmGutter } = measures;
        const sizes: RhythmMeasures = { row: rhythmRow, between: rhythmBetween, over: rhythmOver, gutter: rhythmGutter };
        const rows = Math.floor((this.scroller.clientHeight + UNDER_ROW - LINES_OUT) / rowHeightOf(sizes));
        this.zoom.fit({ bars: data.bars.length, width: barsRoom(width, sizes.gutter), touch, rows });
        const layout = rhythmRows(data.bars, width, sizes, this.zoom.perRow);
        this.layout = layout;
        const context = prepare(this.canvas, width, layout.height);
        context.clearRect(0, 0, width, layout.height);
        for (const row of layout.rows) {
            drawGrid(context, layout, row, data);
            drawStrokes(context, layout, row, data);
        }
        if (layout.rows.length > 0) {
            drawEnd(context, layout, !this.once);
        }
        this.hands.replaceChildren(...layout.rows.flatMap((row) => [handSign(topOf(layout, row), "right"), handSign(lowerOf(layout, row), "left")]));
        this.placeCursor();
        this.tellZoom();
    }

    private tellZoom(): void {
        const report = this.zoom.report();
        const told = JSON.stringify(report);
        if (told !== this.told) {
            this.told = told;
            this.tells.zoom(report);
        }
    }

    /**
     * Moves the cursor to the tick: over the two lanes of the row that holds it, hidden where no bar does; when that is
     * another row than before, the strip scrolls it into view.
     */
    private placeCursor(): void {
        const layout = this.layout;
        const index = layout === null || this.data === null ? -1 : rowOfTick(layout, this.tick);
        this.cursor.hidden = index < 0;
        if (layout === null || index < 0) {
            this.row = -1;
            return;
        }
        const row = layout.rows[index];
        const top = topOf(layout, row) - LINES_OUT;
        this.cursor.style.height = `${footOf(layout, row) + LINES_OUT - top}px`;
        this.cursor.style.transform = `translate(${Math.round(xOfTick(layout, row, this.tick)!)}px, ${top}px)`;
        if (index !== this.row) {
            this.row = index;
            const to = scrollToRow(layout, index, this.scroller.scrollTop, this.scroller.clientHeight);
            if (to !== undefined) {
                this.scroller.scrollTop = to;
            }
        }
    }

    private tapped(event: MouseEvent): void {
        if (this.layout === null) {
            return;
        }
        const box = this.canvas.getBoundingClientRect();
        const tick = tickAt(this.layout, event.clientX - box.left, event.clientY - box.top);
        if (tick !== undefined) {
            this.tells.seek(tick);
        } else if (this.press.wasTap()) {
            this.tells.paper();
        }
    }
}

// MARK: Drawing

/** A stroke stands this much inside its hand's line. */
const STROKE_INSET = 5;
/** From one stroke to the next (canvas IN-10: 6), and the narrowest one. */
const STROKE_APART = 6;
const STROKE_LEAST = 4;
/** A bridge reaches so far into both hands' strokes. */
const BRIDGE_INTO = 16;
/** The lines: a bar's, a beat's, and the end's thick and thin with the gap between them and the repeat's dots. */
const BAR_LINE = 2;
const BEAT_LINE = 1.5;
const END = { thick: 5, thin: 1.5, apart: 8, dot: 2.8 };
/** A bar's number from its line and over the hands' lines, and a beat's from its own, past the bridge on the first. */
const NUMBER = { aside: 12, lift: 16, after: 6, beat: 6, pastBridge: 14 };

/** The top of the right hand's line, of the left hand's, and the foot of that. */
function topOf(layout: RhythmLayout, row: RhythmRow): number {
    return row.top + layout.over;
}

function lowerOf(layout: RhythmLayout, row: RhythmRow): number {
    return topOf(layout, row) + layout.row + layout.between;
}

function footOf(layout: RhythmLayout, row: RhythmRow): number {
    return lowerOf(layout, row) + layout.row;
}

/** A hand's sign before its line, from the kit (roll.css). */
function handSign(top: number, hand: "right" | "left"): HTMLElement {
    const sign = document.createElement("span");
    sign.className = `roll-rhythm-hand ${hand}`;
    sign.style.top = `${top + measures.rhythmRow / 2}px`;
    return sign;
}

/** The two hands' lines, the bars and beats with their numbers. */
function drawGrid(context: CanvasRenderingContext2D, layout: RhythmLayout, row: RhythmRow, data: HandsRhythm): void {
    const x = (tick: number): number => xOfTick(layout, row, tick)!;
    const top = topOf(layout, row);
    const lower = lowerOf(layout, row);
    const foot = footOf(layout, row);
    context.fillStyle = palette.ground;
    for (const y of [top, lower]) {
        context.fillRect(layout.gutter, y, x(endOf(row)) - layout.gutter, layout.row);
    }
    context.textAlign = "left";
    context.textBaseline = "middle";
    for (const bar of row.bars) {
        const [, ...inner] = beatsOf(data, bar);
        context.fillStyle = palette.line;
        for (const { at } of inner) {
            context.fillRect(x(at) - BEAT_LINE / 2, top, BEAT_LINE, foot - top);
        }
        context.fillStyle = palette.barLine;
        context.fillRect(x(bar.onset) - BAR_LINE / 2, top - LINES_OUT, BAR_LINE, foot - top + LINES_OUT * 2);
        context.fillStyle = palette.muted;
        context.font = palette.beatFont;
        for (const { at, number } of beatsOf(data, bar)) {
            context.fillText(String(number), x(at) + (data.together.includes(at) ? NUMBER.pastBridge : NUMBER.beat), top + layout.row + layout.between / 2);
        }
        const at = x(bar.onset) + NUMBER.aside;
        const lacking = lackingMeter(data, bar);
        context.font = palette.numberFont;
        const past = context.measureText(String(bar.number)).width + NUMBER.after;
        context.fillStyle = palette.ink;
        context.fillText(String(bar.number), at, top - NUMBER.lift);
        if (lacking !== undefined) {
            context.font = palette.beatFont;
            context.fillStyle = palette.muted;
            context.fillText(lacking, at + past, top - NUMBER.lift);
        }
    }
    context.fillStyle = palette.barLine;
    context.fillRect(x(endOf(row)) - BAR_LINE / 2, top - LINES_OUT, BAR_LINE, foot - top + LINES_OUT * 2);
}

/** Each hand's strokes in its colour, and a bridge where both strike together. */
function drawStrokes(context: CanvasRenderingContext2D, layout: RhythmLayout, row: RhythmRow, data: HandsRhythm): void {
    const x = (tick: number): number => xOfTick(layout, row, Math.min(tick, endOf(row)))!;
    const inRow = (tick: number): boolean => tick >= row.bars[0].onset && tick < endOf(row);
    const box = (left: number, top: number, width: number, height: number, radius: number): void => {
        context.beginPath();
        context.roundRect(left, top, width, height, radius);
        context.fill();
    };
    for (const [spans, top, colour] of [[data.right, topOf(layout, row), palette.right], [data.left, lowerOf(layout, row), palette.left]] as const) {
        context.fillStyle = colour;
        for (const { onset, end } of spans.filter((stroke) => inRow(stroke.onset))) {
            const width = Math.max(x(end) - x(onset) - STROKE_APART, STROKE_LEAST);
            box(x(onset) + 1, top + STROKE_INSET, width, layout.row - STROKE_INSET * 2, Math.min(measures.rhythmStroke, width / 2));
        }
    }
    context.fillStyle = palette.ink;
    for (const meeting of data.together.filter(inRow)) {
        box(x(meeting) + 1, topOf(layout, row) + layout.row - BRIDGE_INTO, measures.rhythmBridge, layout.between + BRIDGE_INTO * 2, BRIDGE_RADIUS);
    }
}

const BRIDGE_RADIUS = 3;

/** The end of the stretch: a thin line and a thick one, with the repeat's dots where it comes round again. */
function drawEnd(context: CanvasRenderingContext2D, layout: RhythmLayout, repeats: boolean): void {
    const row = layout.rows[layout.rows.length - 1];
    const x = xOfTick(layout, row, endOf(row))!;
    const top = topOf(layout, row) - LINES_OUT;
    const height = footOf(layout, row) + LINES_OUT - top;
    context.fillStyle = palette.ink;
    context.fillRect(x, top, END.thin, height);
    context.fillRect(x + END.apart - END.thin, top, END.thick, height);
    if (repeats) {
        for (const aside of [-1, 1]) {
            context.beginPath();
            context.arc(x - END.dot * 2, top + height / 2 + aside * END.dot * 2, END.dot, 0, Math.PI * 2);
            context.fill();
        }
    }
}
