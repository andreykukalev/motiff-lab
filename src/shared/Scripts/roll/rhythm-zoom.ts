// How many bars a row of the two hands' rhythm holds (roll-rhythm.ts; kit rules, «Падающие ноты», «Масштаб»; canvas IN-10):
// what «Авто» fits to the view, and the musician's own steps, which stay for another place too until «Авто». One owner of
// both, told to the controls Swift draws in the lanes' own words (ZoomReport). Pure, so Node tests it.

import type { ZoomReport, ZoomStep } from "./fall-zoom.js";

/** The strip as it is laid out: its bars, the width they have, a touch target, and the rows seen at once. */
export interface RhythmRoom {
    bars: number;
    width: number;
    touch: number;
    rows: number;
}

/** The bars a row «Авто» may take, the most first; the musician's steps are of one bar. */
const BARS_A_ROW = [8, 4, 2, 1];
/** A bar is easily read from so many touch targets wide on, and is never set narrower than so many. */
const READABLE_TOUCHES = 4;
const NARROWEST_TOUCHES = 2;

function widest({ width, touch }: RhythmRoom, touches: number): number {
    return BARS_A_ROW.find((count) => width / count >= touch * touches) ?? 1;
}

export class RhythmZoom {
    /** The musician's own bars a row; none while «Авто» is on. */
    private own: number | null = null;
    private room: RhythmRoom = { bars: 0, width: 0, touch: 1, rows: 1 };

    /** The strip in another room, or of other bars. */
    fit(room: RhythmRoom): void {
        this.room = room;
    }

    /**
     * The bars a row holds now. «Авто» takes as many as are easily read, and more only where that shows the whole strip at
     * once.
     */
    get perRow(): number {
        return Math.min(this.own ?? this.auto(), this.most);
    }

    step(step: ZoomStep): void {
        switch (step) {
            case "timeIn":
                this.own = Math.max(1, this.perRow - 1);
                break;
            case "timeOut":
                this.own = Math.min(this.most, this.perRow + 1);
                break;
            case "auto":
                this.own = null;
                break;
        }
    }

    report(): ZoomReport {
        return {
            bars: this.perRow, octaves: 0, auto: this.own === null, timeIn: this.perRow > 1, timeOut: this.perRow < this.most,
            keysIn: false, keysOut: false, lower: false, higher: false,
        };
    }

    /** The most a row can hold here: all the bars there are, none too narrow. */
    private get most(): number {
        return Math.max(1, Math.min(this.room.bars, Math.floor(this.room.width / (this.room.touch * NARROWEST_TOUCHES))));
    }

    private auto(): number {
        const readable = widest(this.room, READABLE_TOUCHES);
        const whole = BARS_A_ROW.filter((count) => count >= readable && count <= widest(this.room, NARROWEST_TOUCHES)
            && Math.ceil(this.room.bars / count) <= this.room.rows);
        return whole.at(-1) ?? readable;
    }
}
