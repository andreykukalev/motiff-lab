// What has sounded before the two hands' rhythm came to where it is (roll-rhythm.ts): the music that led into a place, and each
// time round the place since, go on past the line, so nothing is cut off there; before the first sound of a place nothing stands
// (E-large-29; canvas IN-10). Pure: it goes by the ticks it is asked for, frame after frame.

import type { Course } from "./fall-scene.js";

/** A course with its past: `laps` times round its stretch since the sound came into it from `from`. */
export interface PastCourse extends Course {
    laps: number;
}

/** A step this far from a whole time round, in shares of it, is no new one: the sound was led or sent elsewhere. */
const NEAR_ROUND = 0.1;

export class RhythmPast {
    /** The stretch followed, whence the sound came into it, how many times round it has gone, and the tick asked for last. */
    private known: { start: number; end: number; from: number; laps: number; tick: number } | null = null;

    /** The strip is taken away: shown again, it begins anew. */
    forget(): void {
        this.known = null;
    }

    /** `course` with its past as the sound stands at `tick`; remembers both for the next frame. */
    follow(course: Course, tick: number): PastCourse {
        const { span: { start, end }, from, once } = course;
        let { known } = this;
        if (known === null || from < start || known.start !== start || known.end !== end) {
            known = { start, end, from, laps: 0, tick };
        } else if (!once) {
            const back = (known.tick - tick) / (end - start);
            // Back by a whole time round, the place has begun again; on by one, a stroke of the time before was gone to.
            const rounds = Math.round(back);
            known = { ...known, laps: Math.max(0, known.laps + (Math.abs(back - rounds) < NEAR_ROUND ? rounds : 0)), tick };
        } else {
            known = { ...known, tick };
        }
        this.known = known;
        return { ...course, from: known.from, laps: known.laps };
    }
}
