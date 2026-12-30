// The layout of the two hands' rhythm (behaviour, part 9; canvas IN-10, IN-50): the bars in rows, as many to a row as the
// scale says (rhythm-zoom.ts), each as wide as it is long, with where a tick and a point stand, the beats' numbers and an
// incomplete bar's words. Pure, over music-core's answer (`rhythm.hands`), so it is tested without a canvas; roll-rhythm.ts
// draws it.

import { scrollToShow } from "../layout/in-view.js";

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

/** A row of the strip: its bars side by side, its top at `top`. */
export interface RhythmRow {
    bars: RhythmBar[];
    top: number;
}

/** The kit's measures of the strip: a hand's line, between the two, over them, the room for the hands' signs before the bars. */
export interface RhythmMeasures {
    row: number;
    between: number;
    over: number;
    gutter: number;
}

/** The strip laid out in a width: its rows, a tick's width, where the bars start across, and the whole height. */
export interface RhythmLayout extends RhythmMeasures {
    rows: RhythmRow[];
    perTick: number;
    rowHeight: number;
    height: number;
}

/** The room after the bars (canvas IN-10: 24). */
const AFTER_BARS = 24;
/** The room under a row, before the next one's numbers (canvas IN-10: 21). */
export const UNDER_ROW = 21;
/** The bar lines and the cursor go this much past the hands' lines (canvas IN-10: 4). */
export const LINES_OUT = 4;

/** The width the bars of a row have, beside the hands' signs. */
export function barsRoom(width: number, gutter: number): number {
    return Math.max(width - gutter - AFTER_BARS, 1);
}

/** A row's height: the bars' numbers, the right hand's line, the beats' numbers and the left hand's line. */
export function rowHeightOf({ row, between, over }: RhythmMeasures): number {
    return over + row * 2 + between + UNDER_ROW;
}

/** Lays the bars out in rows of `perRow`, a bar as wide as it is long: `perRow` of the longest ones fill a row. */
export function rhythmRows(bars: readonly RhythmBar[], width: number, sizes: RhythmMeasures, perRow: number): RhythmLayout {
    const rowHeight = rowHeightOf(sizes);
    const rows: RhythmRow[] = [];
    for (let at = 0; at < bars.length; at += perRow) {
        rows.push({ bars: bars.slice(at, at + perRow), top: rows.length * rowHeight });
    }
    const longest = Math.max(1, ...bars.map((bar) => bar.end - bar.onset));
    return { ...sizes, rows, perTick: barsRoom(width, sizes.gutter) / (perRow * longest), rowHeight, height: Math.max(rows.length, 1) * rowHeight - UNDER_ROW + LINES_OUT };
}

/** Where a row ends in time. */
export function endOf(row: RhythmRow): number {
    return row.bars[row.bars.length - 1].end;
}

/** Where a tick is across its row; undefined outside it. */
export function xOfTick(layout: RhythmLayout, row: RhythmRow, tick: number): number | undefined {
    const from = row.bars[0].onset;
    return tick >= from && tick <= endOf(row) ? layout.gutter + (tick - from) * layout.perTick : undefined;
}

/** The tick under a point of the strip; undefined beside the bars. */
export function tickAt(layout: RhythmLayout, x: number, y: number): number | undefined {
    const row = layout.rows.find((candidate) => y >= candidate.top && y < candidate.top + layout.rowHeight);
    if (row === undefined || x < layout.gutter) {
        return undefined;
    }
    const tick = Math.round(row.bars[0].onset + (x - layout.gutter) / layout.perTick);
    return tick < endOf(row) ? tick : undefined;
}

/** A beat of a bar: its tick and its number. */
export interface NumberedBeat {
    at: number;
    number: number;
}

/** A bar's beats with their numbers; those of a pickup are the last ones of the full bar that comes after it. */
export function beatsOf(data: HandsRhythm, bar: RhythmBar): NumberedBeat[] {
    const inside = (of: RhythmBar): number[] => data.beats.filter((beat) => beat >= of.onset && beat < of.end);
    const beats = inside(bar);
    const next = data.bars[data.bars.indexOf(bar) + 1];
    const before = bar.number === 0 && next !== undefined ? Math.max(0, inside(next).length - beats.length) : 0;
    return beats.map((at, index) => ({ at, number: before + index + 1 }));
}

/** What an incomplete bar holds, «2/8»: a bar shorter than the most are here; undefined for a whole one. */
export function lackingMeter(data: HandsRhythm, bar: RhythmBar): string | undefined {
    const lengths = data.bars.map((each) => each.end - each.onset);
    const count = (length: number): number => lengths.filter((each) => each === length).length;
    const usual = lengths.reduce((most, length) => (count(length) > count(most) ? length : most), lengths[0]);
    const length = bar.end - bar.onset;
    const [first, second] = data.beats.filter((beat) => beat >= bar.onset && beat < bar.end);
    const beat = (second ?? bar.end) - first;
    const whole = TICKS_PER_WHOLE / beat;
    return length < usual && Number.isInteger(length / beat) && Number.isInteger(whole) ? `${length / beat}/${whole}` : undefined;
}

const TICKS_PER_WHOLE = 1920;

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
