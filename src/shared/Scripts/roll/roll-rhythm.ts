// The rhythm of two hands as one strip (brief 4.4.13; canvas B-42; kit rules, «Весь холст в виде «Лист на пюпитре»»:
// «ритм двух рук на бумаге: правая рука чернилами, левая латунью»): what stands in the falling notes' place when the
// musician asks for the rhythm. Two lines, the right hand over the left, with the beats between them and a bridge where
// the hands strike together; the place's bars run in rows, as many to a row as the scale says (rhythm-zoom.ts). It is the written notes
// shown another way, no analysis: every stroke, beat and meeting comes from music-core (`rhythm.hands`), and this only
// lays them out and draws them, with the sound's cursor where the player is. The strokes are laid out and drawn only
// when the rhythm, the width or the theme changes; the cursor is an element of its own over them, so the sound moving
// neither measures nor draws the canvas again (docs/performance.md: the main thread only draws), and the row the sound
// is in is kept in view. The layout (`rhythmRows`, `tickAt`, `rowOfTick`, `scrollToRow`) is pure, so it is tested
// without a canvas. Colours and measures are the page's palette (roll-palette.ts).

import type { ZoomReport, ZoomStep } from "./fall-zoom.js";
import { RhythmZoom } from "./rhythm-zoom.js";
import { measures, palette, prepare, readPalette } from "./roll-palette.js";
import { scrollToShow } from "../layout/in-view.js";
import { token } from "../layout/tokens.js";
import { ShortPress, tapSlop } from "../score/short-press.js";

/** A stretch of time in ticks. */
export interface RhythmSpan {
    onset: number;
    end: number;
}

/** A bar of the place, with the number it is printed with. */
export interface RhythmBar extends RhythmSpan {
    number: number;
}

/** music-core's `rhythm.hands` answer, as the page is handed it. */
export interface HandsRhythm {
    bars: RhythmBar[];
    beats: number[];
    right: RhythmSpan[];
    left: RhythmSpan[];
    together: number[];
}

/** The words the strip writes and says: each hand's line, and the whole strip for a screen reader. */
export interface RhythmLabels {
    right: string;
    left: string;
    aria: string;
}

/** What the strip tells its host: the tick a tap names, the empty paper touched (kit rules, «Скрыть панели»), and its scale. */
export interface RhythmHost {
    seek(tick: number): void;
    paper(): void;
    zoom(report: ZoomReport): void;
}

/** A row of the strip: its bars side by side from `left`, each `barWidth` wide, its top at `top`. */
export interface RhythmRow {
    bars: RhythmBar[];
    top: number;
}

/** The strip laid out in a width: its rows, a bar's width, where the bars start across, and its whole height. */
export interface RhythmLayout {
    rows: RhythmRow[];
    left: number;
    barWidth: number;
    rowHeight: number;
    lane: number;
    height: number;
}

/** The touch targets a row is high. */
const ROW_TOUCHES = 4;

/** The width the bars of a row have, beside the hands' names. */
export function barsRoom(width: number, touch: number, gutter: number): number {
    return Math.max(width - gutter - touch / 4, 1);
}

/**
 * Lays the bars out in rows of `perRow`, each row a line of bar numbers, the right hand's lane, the beats' line and the
 * left hand's lane, the lanes a touch target high.
 */
export function rhythmRows(bars: readonly RhythmBar[], width: number, touch: number, gutter: number, perRow: number): RhythmLayout {
    const room = barsRoom(width, touch, gutter);
    const lane = touch;
    const rowHeight = lane * ROW_TOUCHES;
    const rows: RhythmRow[] = [];
    for (let at = 0; at < bars.length; at += perRow) {
        rows.push({ bars: bars.slice(at, at + perRow), top: rows.length * rowHeight });
    }
    return { rows, left: gutter, barWidth: room / perRow, rowHeight, lane, height: Math.max(rows.length, 1) * rowHeight };
}

/** Where a tick is across its row, in the bar that holds it; undefined when no bar of the row does. */
export function xOfTick(layout: RhythmLayout, row: RhythmRow, tick: number): number | undefined {
    const index = row.bars.findIndex((bar, i) => tick >= bar.onset && (tick < bar.end || (i === row.bars.length - 1 && tick === bar.end)));
    if (index < 0) {
        return undefined;
    }
    const bar = row.bars[index];
    return layout.left + (index + (tick - bar.onset) / (bar.end - bar.onset)) * layout.barWidth;
}

/** The tick under a point of the strip, inside the bar there; undefined beside the bars. */
export function tickAt(layout: RhythmLayout, x: number, y: number): number | undefined {
    const row = layout.rows.find((candidate) => y >= candidate.top && y < candidate.top + layout.rowHeight);
    const index = Math.floor((x - layout.left) / layout.barWidth);
    const bar = row?.bars[index];
    if (bar === undefined || x < layout.left) {
        return undefined;
    }
    const share = (x - layout.left) / layout.barWidth - index;
    return Math.round(bar.onset + share * (bar.end - bar.onset));
}

/**
 * The row that holds a tick, by its place in `rows`: the row of the bar the tick is in, so a row's first tick is its
 * own and not the end of the row before; the place's last tick is the last row's. -1 when no bar of the strip does.
 */
export function rowOfTick(layout: RhythmLayout, tick: number): number {
    const inside = layout.rows.findIndex((row) => row.bars.some((bar) => tick >= bar.onset && tick < bar.end));
    return inside >= 0 ? inside : layout.rows.findIndex((row) => xOfTick(layout, row, tick) !== undefined);
}

/**
 * Where the strip scrolls to so that a row is wholly seen (brief 4.4.13: the sound's position is seen on the strip
 * while it plays): the row's top when any of it is outside the `viewHeight` seen from `scrollTop`; undefined when it is
 * seen already, or the strip has no such row.
 */
export function scrollToRow(layout: RhythmLayout, index: number, scrollTop: number, viewHeight: number): number | undefined {
    const row = layout.rows[index];
    return row === undefined ? undefined : scrollToShow({ top: row.top, bottom: row.top + layout.rowHeight }, scrollTop, viewHeight);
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
    private data: HandsRhythm | null = null;
    private labels: RhythmLabels = { right: "", left: "", aria: "" };
    private layout: RhythmLayout | null = null;
    private tick = 0;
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
        this.sheet.append(this.canvas, this.cursor);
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

    /** Shows a place's rhythm with its words, or (null) takes the strip away. */
    show(data: HandsRhythm | null, labels?: RhythmLabels): void {
        this.data = data;
        this.labels = labels ?? this.labels;
        this.scroller.hidden = data === null;
        this.canvas.setAttribute("aria-label", this.labels.aria);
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
        const text = (name: string): string => token(`polka-type-${name}`, this.host);
        const measuring = this.canvas.getContext("2d")!;
        measuring.font = text("caption");
        const gutter = Math.ceil(Math.max(measuring.measureText(this.labels.right).width, measuring.measureText(this.labels.left).width)) + measures.fitMargin * 2;
        const { touch } = measures;
        const rows = Math.floor(this.scroller.clientHeight / (touch * ROW_TOUCHES));
        this.zoom.fit({ bars: data.bars.length, width: barsRoom(width, touch, gutter), touch, rows });
        const layout = rhythmRows(data.bars, width, touch, gutter, this.zoom.perRow);
        this.layout = layout;
        const drawing = prepare(this.canvas, width, layout.height);
        drawing.clearRect(0, 0, width, layout.height);
        for (const row of layout.rows) {
            this.drawRow(drawing, layout, row, data, { caption: text("caption"), number: text("label-sm") });
        }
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
        const reach = measures.knobRadius * 2;
        const top = row.top + layout.lane - reach;
        this.cursor.style.height = `${layout.lane * 2.5 + reach * 2}px`;
        this.cursor.style.transform = `translate(${Math.round(xOfTick(layout, row, this.tick)!) - 1}px, ${top}px)`;
        if (index !== this.row) {
            this.row = index;
            const to = scrollToRow(layout, index, this.scroller.scrollTop, this.scroller.clientHeight);
            if (to !== undefined) {
                this.scroller.scrollTop = to;
            }
        }
    }

    private drawRow(context: CanvasRenderingContext2D, layout: RhythmLayout, row: RhythmRow, data: HandsRhythm, fonts: { caption: string; number: string }): void {
        const { lane, left, barWidth } = layout;
        const right = left + row.bars.length * barWidth;
        const top = row.top + lane;
        const between = top + lane;
        const lower = between + lane / 2;
        const radius = measures.knobRadius;
        const x = (tick: number): number | undefined => xOfTick(layout, row, tick);
        const inRow = (tick: number): boolean => tick >= row.bars[0].onset && tick < row.bars[row.bars.length - 1].end;

        context.textBaseline = "middle";
        context.fillStyle = palette.ground;
        for (const y of [top, lower]) {
            context.beginPath();
            context.roundRect(left - radius, y, right - left + radius * 2, lane, radius);
            context.fill();
        }
        context.font = fonts.caption;
        context.textAlign = "right";
        context.fillStyle = palette.muted;
        context.fillText(this.labels.right, left - measures.fitMargin, top + lane / 2);
        context.fillText(this.labels.left, left - measures.fitMargin, lower + lane / 2);

        context.font = fonts.number;
        context.textAlign = "left";
        row.bars.forEach((bar, index) => {
            const at = Math.round(left + index * barWidth);
            context.fillStyle = palette.ink;
            context.fillText(String(bar.number), at + radius, row.top + lane / 2);
            context.fillStyle = palette.barLine;
            context.fillRect(at, top - radius, 1, lower + lane + radius - (top - radius));
        });
        context.fillStyle = palette.barLine;
        context.fillRect(Math.round(right), top - radius, 1, lower + lane + radius - (top - radius));

        context.fillStyle = palette.muted;
        for (const beat of data.beats.filter(inRow)) {
            context.beginPath();
            context.arc(x(beat)!, between + lane / 4, radius / 2, 0, Math.PI * 2);
            context.fill();
        }

        const strokes = (spans: readonly RhythmSpan[], y: number, colour: string, marked: boolean): void => {
            for (const span of spans.filter((stroke) => inRow(stroke.onset))) {
                const from = x(span.onset)!;
                const to = Math.max(x(Math.min(span.end, row.bars[row.bars.length - 1].end)) ?? right, from + radius * 2);
                const box = { x: from + 1, y: y + radius, w: Math.max(to - from - radius, radius), h: lane - radius * 2 };
                context.fillStyle = colour;
                context.beginPath();
                context.roundRect(box.x, box.y, box.w, box.h, radius);
                context.fill();
                if (marked) {
                    // The left hand differs by more than its colour (WCAG 1.4.1): a line along each stroke.
                    context.fillStyle = palette.leftMark;
                    context.fillRect(box.x + radius, box.y + box.h / 2, Math.max(box.w - radius * 2, 1), 1);
                }
            }
        };
        strokes(data.right, top, palette.right, false);
        strokes(data.left, lower, palette.left, true);

        context.fillStyle = palette.ink;
        for (const meeting of data.together.filter(inRow)) {
            context.beginPath();
            context.roundRect(x(meeting)! + 1, top + lane - radius, radius, lower - top - lane + radius * 2, radius / 2);
            context.fill();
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
