// The two hands' rhythm as one running strip (behavior.md, part 9; canvas IN-10, IN-50): time goes from right to left, and
// what sounds now stands at a line that never moves. Where each bar and stroke of the stretch is for the moment at the
// line, the time round before it and the next ones included. Pure, over music-core's
// answer (`rhythm.hands`), so it is tested without a canvas; roll-rhythm.ts draws it.

import type { PastCourse } from "./rhythm-past.js";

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
    right: RhythmSpan[];
    left: RhythmSpan[];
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
}

export interface RhythmScene {
    bars: PlacedBar[];
    right: PlacedStroke[];
    left: PlacedStroke[];
}

/** What is seen of the rhythm with the sound at `view.tick`: the stretch once, or lap after lap as far as the strip reaches either way, so that nothing of it goes as the place begins again. */
export function rhythmScene(data: HandsRhythm, course: PastCourse, view: RhythmView): RhythmScene {
    const scene: RhythmScene = { bars: [], right: [], left: [] };
    const { span, once, from } = course;
    const length = span.end - span.start;
    if (length <= 0 || view.scale <= 0) {
        return scene;
    }
    const last = view.tick + (view.width - view.line) / view.scale;
    // The first lap seen: that by which the sound came into the place, or the one at the strip's left edge.
    const first = -course.laps * length;
    const atEdge = Math.min(0, Math.floor((view.tick - view.line / view.scale - span.start) / length)) * length;
    const starts = (lap: number): number => (lap === first ? from : span.start);
    for (let lap = Math.max(first, atEdge); starts(lap) + lap < last; lap += once && lap >= 0 ? Infinity : length) {
        addLap(scene, data, { from: starts(lap), end: span.end, lap }, view);
    }
    return scene;
}

function addLap(scene: RhythmScene, data: HandsRhythm, { from, end, lap }: { from: number; end: number; lap: number }, view: RhythmView): void {
    const x = (tick: number): number => view.line + (tick + lap - view.tick) * view.scale;
    const inside = (tick: number): boolean => tick >= from && tick < end;
    const seen = (left: number, right: number): boolean => right > 0 && left < view.width;
    for (const bar of data.bars.filter(({ onset, end: over }) => inside(onset) && seen(x(onset), x(over)))) {
        scene.bars.push({ x: x(bar.onset), number: bar.number });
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
}
