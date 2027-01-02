// The two hands' rhythm as one running strip (behavior.md, part 9; canvas IN-10, IN-50): time goes from right to left, and
// what sounds now stands at a line that never moves. Where each bar, beat and stroke of the stretch is for the moment at the
// line, the next time round after it included, the beats' numbers and an incomplete bar's words. Pure, over music-core's
// answer (`rhythm.hands`), so it is tested without a canvas; roll-rhythm.ts draws it.

import type { Course } from "./fall-scene.js";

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

/** The line of the sound stands at this share of the strip's width (canvas IN-10: 287 of 1194). */
const LINE = 0.24;

export function lineAt(width: number): number {
    return Math.round(width * LINE);
}

/** The moment shown: the tick at the line, where the line is, pixels a tick, and the strip's width. */
export interface RhythmView {
    tick: number;
    line: number;
    scale: number;
    width: number;
}

/** A stroke of a hand across the strip, and the tick it starts at: `start` counted on from the lap that sounds. */
export interface PlacedStroke {
    onset: number;
    start: number;
    left: number;
    right: number;
}

export interface PlacedBar {
    x: number;
    number: number;
    /** What an incomplete bar holds, «2/8». */
    lacking: string | undefined;
}

export interface PlacedBeat {
    x: number;
    number: number;
    /** Both hands strike there, and a bridge stands at it. */
    together: boolean;
}

export interface RhythmScene {
    bars: PlacedBar[];
    beats: PlacedBeat[];
    right: PlacedStroke[];
    left: PlacedStroke[];
    /** Where both hands strike together. */
    together: number[];
}

/** What is seen of the rhythm with the sound at `view.tick`: the stretch once, or lap after lap as far as the strip reaches. */
export function rhythmScene(data: HandsRhythm, course: Course, view: RhythmView): RhythmScene {
    const scene: RhythmScene = { bars: [], beats: [], right: [], left: [], together: [] };
    const { span, once } = course;
    const length = span.end - span.start;
    if (length <= 0 || view.scale <= 0) {
        return scene;
    }
    const last = view.tick + (view.width - view.line) / view.scale;
    for (let lap = 0; (lap === 0 ? course.from : span.start + lap) < last; lap += once ? Infinity : length) {
        addLap(scene, data, { from: lap === 0 ? course.from : span.start, end: span.end, lap }, view);
    }
    return scene;
}

function addLap(scene: RhythmScene, data: HandsRhythm, { from, end, lap }: { from: number; end: number; lap: number }, view: RhythmView): void {
    const x = (tick: number): number => view.line + (tick + lap - view.tick) * view.scale;
    const inside = (tick: number): boolean => tick >= from && tick < end;
    const seen = (left: number, right = left): boolean => right > 0 && left < view.width;
    // A bar the place begins inside has no line there, but its beats have their numbers.
    for (const bar of data.bars.filter(({ onset, end: over }) => over > from && onset < end && seen(x(onset), x(over)))) {
        if (inside(bar.onset)) {
            scene.bars.push({ x: x(bar.onset), number: bar.number, lacking: lackingMeter(data, bar) });
        }
        for (const { at, number } of beatsOf(data, bar).filter((beat) => inside(beat.at) && seen(x(beat.at)))) {
            scene.beats.push({ x: x(at), number, together: data.together.includes(at) });
        }
    }
    for (const hand of ["right", "left"] as const) {
        for (const stroke of data[hand].filter(({ onset }) => inside(onset))) {
            const left = x(stroke.onset);
            const right = x(Math.min(stroke.end, end));
            if (seen(left, right)) {
                scene[hand].push({ onset: stroke.onset, start: stroke.onset + lap, left, right });
            }
        }
    }
    scene.together.push(...data.together.filter((tick) => inside(tick) && seen(x(tick))).map(x));
}

/** A beat of a bar: its tick and its number. */
export interface NumberedBeat {
    at: number;
    number: number;
}

/** A bar's beats with their numbers: of a place that begins inside the bar its later ones, and a pickup's are the last ones of the full bar that comes after it. */
export function beatsOf(data: HandsRhythm, bar: RhythmBar): NumberedBeat[] {
    const inside = (of: RhythmBar): number[] => data.beats.filter((beat) => beat >= of.onset && beat < of.end);
    const beats = inside(bar);
    const next = data.bars[data.bars.indexOf(bar) + 1];
    const before = bar.number === 0 && next !== undefined ? Math.max(0, inside(next).length - beats.length) : 0;
    const unheard = Math.round((beats[0] - bar.onset) / ((beats[1] ?? bar.end) - beats[0]));
    return beats.map((at, index) => ({ at, number: before + unheard + index + 1 }));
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
