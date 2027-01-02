// How many bars the two hands' rhythm shows from the line of the sound on (roll-rhythm.ts; behavior.md, part 9; canvas IN-10,
// IN-50): each opening begins with as many whole bars as the canvas shows sixteenths, and after that only the musician's own
// steps and pinch change them. One owner of the number, told to the controls Swift draws in the lanes' own words
// (ZoomReport). Pure, so Node tests it.

import type { ZoomReport, ZoomStep } from "./fall-zoom.js";

/** The strip as it is laid out: the longest bar's ticks, the width from the line on, and a touch target's. */
export interface RhythmRoom {
    barTicks: number;
    width: number;
    touch: number;
}

/** What an opening shows: thirty sixteenths (canvas IN-10, IN-50), in whole bars. */
const OPENING_TICKS = 30 * 120;
/** The most bars the steps go to, none narrower than two touch targets. */
const MOST_BARS = 16;
const NARROWEST_TOUCHES = 2;

export class RhythmZoom {
    /** The musician's own number of bars, whole but while two fingers are spreading them; none before they set one. */
    private own: number | null = null;
    private room: RhythmRoom = { barTicks: 1920, width: 0, touch: 1 };

    /** The strip opens: what the musician set the last time is not remembered. */
    open(): void {
        this.own = null;
    }

    /** The strip in another room, or of other bars. */
    fit(room: RhythmRoom): void {
        this.room = room;
    }

    /** Pixels a tick. */
    get scale(): number {
        return this.room.width / (this.bars * this.room.barTicks);
    }

    private get bars(): number {
        return Math.min(this.most, Math.max(1, this.own ?? Math.round(OPENING_TICKS / this.room.barTicks)));
    }

    step(step: ZoomStep): void {
        if (step === "timeIn") {
            this.own = Math.ceil(this.bars) - 1;
        } else if (step === "timeOut") {
            this.own = Math.floor(this.bars) + 1;
        }
        this.settle();
    }

    /** Two fingers' scale, in pixels a tick; `settle` makes whole bars of it once they are lifted. */
    scaleTo(scale: number): void {
        this.own = this.room.width / (scale * this.room.barTicks);
    }

    settle(): void {
        this.own &&= Math.round(this.bars);
    }

    report(): ZoomReport {
        const bars = Math.round(this.bars);
        return {
            bars, octaves: 0, timeIn: bars > 1, timeOut: bars < this.most,
            keysIn: false, keysOut: false, lower: false, higher: false,
        };
    }

    private get most(): number {
        return Math.max(1, Math.min(MOST_BARS, Math.floor(this.room.width / (this.room.touch * NARROWEST_TOUCHES))));
    }
}
