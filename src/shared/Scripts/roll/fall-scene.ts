// What falls onto the keyboard at one moment (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на
// клавиши»): each note of the stretch that sounds as a lane over its key, its lower edge at the line of the sound as the
// note starts and its upper one as it ends, the bar lines with their numbers, and the keys the lanes touch. After the
// stretch's end its start follows without a gap, as the sound repeats it; one that sounds `once`, with no place chosen, ends
// there. A note held past the stretch's end is cut there, and one that started before it does not sound, so it is not shown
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
    /** The tick at the line. */
    tick: number;
    /** Pixels a tick. */
    scale: number;
    /** Where the line of the sound stands: the top of the keys. The view's own top is 0. */
    line: number;
    keys: KeyLayout;
    lane: LaneMeasures;
}

export interface Lane {
    note: RollNote;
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
    /** The lines of the beats between the bar lines. */
    beats: number[];
}

/** A lane is never drawn lower than this, in pixels, however short its note. */
const LOWEST_LANE = 4;
/** A bar line this near the view's top is not in view yet: a place shown whole ends there, and its start again is above. */
const EDGE = 1;

export function fallScene(model: RollModel, view: FallView): FallScene {
    const scene: FallScene = { lanes: [], bars: [], beats: [] };
    const { span, tick, scale, line } = view;
    const length = span.end - span.start;
    if (length <= 0 || scale <= 0) {
        return scene;
    }
    const last = tick + line / scale;
    // Each lap that reaches into the view, the one that sounds first.
    for (let lap = 0; span.start + lap < last; lap += view.once ? Infinity : length) {
        const from = Math.max(span.start, tick - lap);
        const to = Math.min(span.end, last - lap);
        addLanes(scene.lanes, model, view, lap, { start: from, end: to });
        addBars(scene, model, view, lap);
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
            lanes.push({ note, left: keys.centre(note.pitch) - width / 2, width, top, bottom, touches: bottom >= line });
        }
    }
}

function addBars({ bars, beats }: FallScene, model: RollModel, view: FallView, lap: number): void {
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
    for (const beat of model.bars.filter((bar) => bar.end > span.start && bar.onset < span.end).flatMap(beatsInside)) {
        if (beat > span.start && beat < span.end) {
            seen(beat, (y) => beats.push(y));
        }
    }
}

/** The beats of a bar after its line; those of a pickup are counted back from its end, as in the full bar it is part of. */
function beatsInside({ onset, end, beat, number }: RollBar): number[] {
    if (beat <= 0) {
        return [];
    }
    const first = number === 0 ? (end - onset) % beat || beat : beat;
    return Array.from({ length: Math.ceil((end - onset - first) / beat) }, (_, index) => onset + first + index * beat);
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

/** A name beside its lane: its left edge and the baseline's y. */
export interface PlacedName {
    text: string;
    x: number;
    y: number;
}

/**
 * The reference notes' names (brief 4.4.9, 4.5.9: only theirs) beside their lanes' lower ends: on the right, or on the left
 * where another lane or the view's edge (`right`) is in the way; a name with no room on either side is left out (E-fall-4).
 */
export function placeNames(lanes: readonly Lane[], names: ReadonlyMap<string, string>, room: { left: number; right: number; line: number; gap: number; height: number; width: (text: string) => number }): PlacedName[] {
    const placed: PlacedName[] = [];
    for (const lane of lanes) {
        const text = names.get(lane.note.id);
        const y = Math.min(lane.bottom, room.line);
        if (text === undefined || y - room.height < 0) {
            continue;
        }
        const width = room.width(text);
        const free = (x: number): boolean => x >= room.left && x + width <= room.right
            && !lanes.some((other) => other !== lane && other.left < x + width && other.left + other.width > x && other.top < y && other.bottom > y - room.height);
        const x = [lane.left + lane.width + room.gap, lane.left - room.gap - width].find(free);
        if (x !== undefined) {
            placed.push({ text, x, y });
        }
    }
    return placed;
}
