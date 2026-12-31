// What falls onto the keyboard at one moment (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на
// клавиши»): each note of the stretch that sounds as a lane over its key, its lower edge at the line of the sound as the
// note starts and its upper one as it ends, the bar lines with their numbers, and the keys the lanes touch. After the
// stretch's end its start follows without a gap, as the sound repeats it; one that sounds `once`, with no place chosen, ends
// there. While the sound is still on its way to the stretch, what it plays before it falls first. A note held past the stretch's end is cut there, and one that started before it does not sound, so it is not shown
// (E-fall-3). Pure geometry: the painter draws it, Node tests it.

import type { Span } from "../playback/playback-model.js";
import type { KeyLayout } from "./fall-keys.js";
import type { RollBar, RollModel, RollNote } from "./roll-model.js";

/** The kit's measures of a lane, in pixels but `width`, a share of a white key. */
export interface LaneMeasures {
    /** How much shorter a lane is than its note, so that a note struck again shows as a new one. */
    gap: number;
    width: number;
}

export interface FallView {
    /** The stretch that sounds, round and round, or `once`. */
    span: Span;
    once: boolean;
    /** From where the first lap falls: earlier than the stretch while the sound is on its way to it. */
    from: number;
    /** The tick at the line. */
    tick: number;
    /** Pixels a tick. */
    scale: number;
    /** Where the line of the sound stands: the top of the keys. The view's own top is 0. */
    line: number;
    keys: KeyLayout;
    lane: LaneMeasures;
    /** The step the notes are changed by, whose lines stand in place of the beats'; none while they are only played. */
    step?: number;
}

export interface Lane {
    note: RollNote;
    /** Where its note starts, counted on from the lap that sounds: past the stretch's end in the next one. */
    start: number;
    left: number;
    width: number;
    top: number;
    /** The note's start; under the line once it sounds. */
    bottom: number;
    /** Whether the lane touches its key now. */
    touches: boolean;
}

/** A bar line across the lanes, with its number; none where the stretch starts inside a bar. */
export interface FallBar {
    y: number;
    number: number | null;
}

export interface FallScene {
    lanes: Lane[];
    bars: FallBar[];
    /** The lines of the beats between the bar lines, or of the step's eighths. */
    beats: number[];
    /** The step's other lines. */
    steps: number[];
}

/** A lane is never drawn lower than this, in pixels, however short its note. */
const LOWEST_LANE = 4;
/** A bar line this near the view's top is not in view yet: a place shown whole ends there, and its start again is above. */
const EDGE = 1;

/** What falls with the sound at `tick`: the stretch, `once` or round and round, `from` where. */
export type Course = Pick<FallView, "span" | "once" | "from">;

/**
 * The course of a stretch, as the sound takes it in a `piece`: inside it, the stretch round and round, or `once` up to and at its
 * end; before it, the piece up to it and then that; past it, the piece once to its end, where the repeat waits (E-fall-1).
 */
export function courseOf(span: Span, tick: number, piece: Span, once = false): Course {
    if (isPast(span, tick, once)) {
        return { span: { start: Math.min(piece.start, span.start), end: Math.max(piece.end, span.end) }, once: true, from: piece.start };
    }
    return { span, once, from: tick < span.start ? Math.min(piece.start, span.start) : span.start };
}

/** Whether the sound at `tick` has left the stretch by its end, where one that falls `once` stands as it is over. */
export function isPast(span: Span, tick: number, once: boolean): boolean {
    return once ? tick > span.end : tick >= span.end;
}

export function fallScene(model: RollModel, view: FallView): FallScene {
    const scene: FallScene = { lanes: [], bars: [], beats: [], steps: [] };
    const { span, tick, scale, line } = view;
    const length = span.end - span.start;
    if (length <= 0 || scale <= 0) {
        return scene;
    }
    const last = tick + line / scale;
    // Each lap that reaches into the view, the one that sounds first.
    for (let lap = 0; (lap === 0 ? view.from : span.start + lap) < last; lap += view.once ? Infinity : length) {
        const falls = lap === 0 ? { ...view, span: { start: view.from, end: span.end } } : view;
        const from = Math.max(falls.span.start, tick - lap);
        const to = Math.min(span.end, last - lap);
        addLanes(scene.lanes, model, falls, lap, { start: from, end: to });
        addBars(scene, model, falls, lap);
    }
    return scene;
}

function addLanes(lanes: Lane[], model: RollModel, view: FallView, lap: number, seen: Span): void {
    const { span, tick, scale, line, keys, lane } = view;
    const width = keys.white * lane.width;
    for (const index of model.inRange(seen.start, seen.end)) {
        const note = model.notes[index];
        if (note.onset < span.start || !keys.holds(note.pitch)) {
            continue;
        }
        const bottom = line - (note.onset + lap - tick) * scale;
        const top = Math.min(line - (Math.min(note.end, span.end) + lap - tick) * scale + lane.gap, bottom - LOWEST_LANE);
        if (top < line) {
            lanes.push({ note, start: note.onset + lap, left: keys.centre(note.pitch) - width / 2, width, top, bottom, touches: bottom >= line });
        }
    }
}

function addBars({ bars, beats, steps }: FallScene, model: RollModel, view: FallView, lap: number): void {
    const { span, tick, scale, line } = view;
    const seen = (at: number, add: (y: number) => void): void => {
        const y = line - (at + lap - tick) * scale;
        if (y >= EDGE && y <= line) {
            add(y);
        }
    };
    const inside = model.bars.filter((bar) => bar.onset >= span.start && bar.onset < span.end);
    if (inside[0]?.onset !== span.start) {
        seen(span.start, (y) => bars.push({ y, number: null }));
    }
    for (const bar of inside) {
        seen(bar.onset, (y) => bars.push({ y, number: bar.number }));
    }
    for (const bar of model.bars.filter((each) => each.end > span.start && each.onset < span.end)) {
        const eighths = view.step === undefined ? null : new Set(linesOf(bar, EIGHTH));
        for (const at of linesOf(bar, view.step ?? bar.beat).filter((each) => each > span.start && each < span.end)) {
            seen(at, (y) => (eighths?.has(at) === false ? steps : beats).push(y));
        }
    }
}

/** An eighth, in ticks. */
const EIGHTH = 240;

/** The lines `every` so many ticks of a bar, after its own; those of a pickup are counted back from its end, as in the full bar it is part of. */
export function linesOf({ onset, end, number }: RollBar, every: number): number[] {
    if (every <= 0) {
        return [];
    }
    const first = number === 0 ? (end - onset) % every || every : every;
    return Array.from({ length: Math.max(0, Math.ceil((end - onset - first) / every)) }, (_, index) => onset + first + index * every);
}

/** A bar's number and the middle of its height. */
export interface PlacedNumber {
    number: number;
    y: number;
}

/**
 * The bars' numbers over their lines by `lift`, the highest one no higher than `top`, each at least `apart` from the next:
 * where the lines stand closer, only every second, fourth… bar keeps its number, so that it is the same bars' as they fall (E-fall-4).
 */
export function placeNumbers(bars: readonly FallBar[], room: { lift: number; top: number; apart: number }): PlacedNumber[] {
    const lines = [...bars].sort((a, b) => b.y - a.y);
    // The widest: a short bar at the place's end does not take the others' numbers.
    const widest = Math.max(0, ...lines.slice(1).map((bar, index) => lines[index].y - bar.y));
    let every = 1;
    while (widest > 0 && widest * every < room.apart && every < lines.length) {
        every *= 2;
    }
    const placed: PlacedNumber[] = [];
    for (const { y, number } of lines) {
        const at = Math.max(y - room.lift, room.top);
        const under = placed.at(-1);
        if (number !== null && (number - 1) % every === 0 && (under === undefined || under.y - at >= room.apart)) {
            placed.push({ number, y: at });
        }
    }
    return placed;
}

/** A lane's name: its left edge and the baseline's y; `inside` the lane, or beside it. */
export interface PlacedName {
    text: string;
    x: number;
    y: number;
    inside: boolean;
    hand: number;
}

/** What the names stand by: the view's right edge, the line of the sound, and the measures of a name. */
export interface NameRoom {
    right: number;
    line: number;
    /** From a lane to the name beside it. */
    gap: number;
    /** The height of a name. */
    height: number;
    /** A name's width inside its lane and beside it. */
    inside(text: string): number;
    beside(text: string): number;
}

/** From a name inside a lane to the lane's sides, at least. */
const NAME_INSET = 2;
/** From the middle of a name's letters down to their baseline, and from a lane's foot up to that of the name beside it (canvas IN-11). */
const NAME_HALF = 5.5;
const NAME_FOOT = 4.5;

/**
 * The notes' names (canvas IN-07, IN-11): in the middle of what is seen of the lane over the line, or, where the lane is too
 * narrow or too low for it, at the lane's foot on its right. One that would lie there on another lane or another name, or
 * past the view's edge, is left out (E-fall-4).
 */
export function placeNames(lanes: readonly Lane[], room: NameRoom): PlacedName[] {
    const placed: PlacedName[] = [];
    const beside: { left: number; right: number; y: number }[] = [];
    for (const lane of lanes) {
        const { name: text, hand } = lane.note;
        const foot = Math.min(lane.bottom, room.line);
        if (text === "" || foot <= 0) {
            continue;
        }
        const width = room.inside(text);
        if (foot - lane.top >= room.height && width + NAME_INSET * 2 <= lane.width) {
            placed.push({ text, x: lane.left + (lane.width - width) / 2, y: (lane.top + foot) / 2 + NAME_HALF, inside: true, hand });
            continue;
        }
        const left = lane.left + lane.width + room.gap;
        const right = left + room.beside(text);
        const free = right <= room.right
            && !lanes.some((other) => other !== lane && other.left < right && other.left + other.width > left && other.top < foot && other.bottom > foot - room.height)
            && !beside.some((other) => other.left < right && other.right > left && Math.abs(other.y - foot) < room.height);
        if (free) {
            beside.push({ left, right, y: foot });
            placed.push({ text, x: left, y: foot - NAME_FOOT, inside: false, hand });
        }
    }
    return placed;
}

/** The lane at a point, or the nearest no further than `reach` from it; of two that overlap, a semitone apart, the one whose middle is nearer. */
export function laneNear(lanes: readonly Lane[], x: number, y: number, reach: number): Lane | undefined {
    const away = (lane: Lane): number =>
        Math.hypot(Math.max(lane.left - x, 0, x - lane.left - lane.width), Math.max(lane.top - y, 0, y - lane.bottom));
    const aside = (lane: Lane): number => Math.abs(lane.left + lane.width / 2 - x);
    const near = lanes.map((lane) => ({ lane, away: away(lane) })).filter((each) => each.away <= reach);
    return near.sort((a, b) => a.away - b.away || aside(a.lane) - aside(b.lane))[0]?.lane;
}
