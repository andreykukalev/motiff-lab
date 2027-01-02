// What has sounded before the two hands' rhythm came to where it is (roll-rhythm.ts): the music that led into a place goes on
// past the line as the place begins, and each time round after it, so nothing is cut off there (E-large-29). Pure: it goes by
// the ticks it is asked for, frame after frame.

import type { Course } from "./fall-scene.js";

/** A course with its past: `laps` times round since the sound came into it from `from`; undefined: round and round all along. */
export interface PastCourse extends Course {
    laps?: number;
}

export class RhythmPast {
    /** The place the sound came into from before it, from where, how many times round since, and the tick asked for last; null: it began inside. */
    private entered: { start: number; end: number; from: number; laps: number; tick: number } | null = null;

    /** `course` with its past as the sound stands at `tick`; remembers both for the next frame. */
    follow(course: Course, tick: number): PastCourse {
        const { span: { start, end }, from, once } = course;
        if (from < start) {
            this.entered = { start, end, from, laps: 0, tick };
            return { ...course, laps: 0 };
        }
        const { entered } = this;
        if (entered === null || entered.start !== start || entered.end !== end) {
            this.entered = null;
            return course;
        }
        // Back by most of the place's length is the place begun again; on by as much, a stroke of the time round before gone to.
        const rounds = once ? 0 : Math.round((entered.tick - tick) / (end - start));
        entered.laps = Math.max(0, entered.laps + rounds);
        entered.tick = tick;
        return { ...course, from: entered.from, laps: entered.laps };
    }
}
