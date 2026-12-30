// How much the falling notes show (brief, part 9; kit rules, «Падающие ноты»; canvas IN-05 to IN-08): whole bars in the view's
// height and whole octaves across it, which the row over the lanes says in words. While «Авто» is on, the best view is
// chosen by itself: every octave the place's notes need, and as many bars as show a few seconds ahead at the present tempo.
// The musician's own − or + or pinch switches it off, and from then on nothing but the next one changes the bars; the
// octaves grow only where another place's notes need more, and are back after it. FallZoom is the one owner of it all. Pure, so Node tests it.

import type { Span } from "../playback/playback-model.js";
import { type KeyRange, MOST_OCTAVES, OCTAVE, octaveAside, octaveRange, octavesFor, rangeFor, shifted, whitesOf } from "./fall-keys.js";

/**
 * The place the view shows: its stretch of time, a bar's length in it and the ends of its notes' pitches; `whole` where no
 * place is chosen and the piece goes on from the cursor (canvas IN-08), which has nothing to show whole.
 */
export interface Place {
    span: Span;
    barTicks: number;
    lowest: number;
    highest: number;
    /** The ends of the place's own notes, where those in view reach farther: the sound is outside it. */
    ownLowest: number;
    ownHighest: number;
    whole: boolean;
}

/** What is in view, for the controls Swift draws: how many bars and octaves, whether «Авто» is on, and which steps are left. */
export interface ZoomReport {
    bars: number;
    octaves: number;
    auto: boolean;
    timeIn: boolean;
    timeOut: boolean;
    keysIn: boolean;
    keysOut: boolean;
    lower: boolean;
    higher: boolean;
}

/** A step of a control: a bar fewer or more, an octave fewer or more, the keys an octave lower or higher, «Авто». */
export type ZoomStep = "timeIn" | "timeOut" | "keysIn" | "keysOut" | "lower" | "higher" | "auto";

/** What «Авто» keeps to, the kit's tokens (`size.fall-bar-min`, `behavior.fall-ahead-min` and `-max`), tuned there alone. */
export interface AutoLimits {
    /** The lowest a sixteenth may be, in pixels. */
    sixteenth: number;
    /** The fewest and the most seconds to see ahead. */
    aheadMin: number;
    aheadMax: number;
}

/** The most bars the steps go to, or the whole of a longer place that is chosen. */
const MOST_BARS = 16;
const TICKS_PER_SIXTEENTH = 120;
/** The app's tempo for a piece that states none, ♩ = 80, until Swift has told the place's own, in ticks a second. */
const PACE = 640;
/** What a quotient may lack of a whole number and still be it. */
const ROUNDING = 1e-6;

/**
 * The whole bars «Авто» shows in a view this high: the most that are no more than `aheadMax` seconds at `pace` ticks a
 * second, one more where those are fewer than `aheadMin`, but no more than keep a sixteenth as high as it must be; one at least.
 */
export function autoBars(height: number, barTicks: number, pace: number, limits: AutoLimits): number {
    const seconds = barTicks / pace;
    const most = Math.floor(limits.aheadMax / seconds + ROUNDING);
    const ahead = most * seconds < limits.aheadMin - ROUNDING ? most + 1 : most;
    const legible = Math.floor(height * TICKS_PER_SIXTEENTH / (limits.sixteenth * barTicks) + ROUNDING);
    return Math.max(1, Math.min(ahead, legible));
}

export class FallZoom {
    private place: Place | null = null;
    private height = 0;
    private pace = PACE;
    /** The bars in view: whole, but while two fingers are spreading them. */
    private bars = 1;
    private shownRange: KeyRange = octaveRange(1, 60, 60);
    /** The keys the musician's scale has, which the view goes back to from notes that needed others (E-fall-19). */
    private own = this.shownRange;
    private auto = true;

    constructor(private readonly limits: () => AutoLimits) {}

    /** Pixels a tick; 0 before there is a place and a height. */
    get scale(): number {
        return this.place === null ? 0 : this.height / (this.bars * this.place.barTicks);
    }

    get range(): KeyRange {
        return this.shownRange;
    }

    /** Shows a place, or none. */
    show(place: Place | null): void {
        this.place = place;
        if (this.auto) {
            this.fit();
        } else if (place !== null) {
            this.bars = Math.min(this.bars, this.mostBars(place));
            this.shownRange = rangeFor(this.own, place.lowest, place.highest);
        }
    }

    /** The lanes' height, from the line of the sound to the view's top. */
    resize(height: number): void {
        if (height !== this.height) {
            this.height = height;
            this.fit();
        }
    }

    /** The tempo the place sounds at now, in ticks a second; `fit` shows what «Авто» makes of it. */
    setPace(pace: number): void {
        this.pace = pace;
    }

    /** What «Авто» gives the place in the view as it is; nothing once the musician has set the scale. */
    fit(): void {
        if (!this.auto || this.place === null) {
            return;
        }
        const { lowest, highest, barTicks } = this.place;
        this.shownRange = octaveRange(octavesFor(lowest, highest), lowest, highest);
        if (this.height > 0) {
            this.bars = autoBars(this.height, barTicks, this.pace, this.limits());
        }
    }

    step(step: ZoomStep): void {
        if (this.place === null || this.height <= 0) {
            return;
        }
        switch (step) {
            case "timeIn":
                this.barsTo(Math.ceil(this.bars) - 1);
                break;
            case "timeOut":
                this.barsTo(Math.floor(this.bars) + 1);
                break;
            case "keysIn":
                this.keysTo(Math.ceil(whitesOf(this.shownRange) / OCTAVE) - 1);
                break;
            case "keysOut":
                this.keysTo(Math.floor(whitesOf(this.shownRange) / OCTAVE) + 1);
                break;
            case "lower":
            case "higher":
                this.showKeys(octaveAside(this.shownRange, step === "higher"));
                break;
            case "auto":
                this.auto = true;
                this.fit();
                break;
        }
    }

    /** Two fingers' scale, in pixels a tick; `settle` makes whole bars of it once they are lifted. */
    scaleTo(scale: number): void {
        if (this.place !== null && this.height > 0) {
            this.barsTo(this.height / (scale * this.place.barTicks));
        }
    }

    settle(): void {
        this.bars = Math.round(this.bars);
    }

    /**
     * The musician's octaves, made whole, and no fewer than the place's notes need: round those notes, or while the number
     * stays `from`'s, those keys moved by about `by` white ones, whole octaves still.
     */
    keysTo(octaves: number, from: KeyRange = this.shownRange, by = 0): void {
        const place = this.place;
        if (place === null) {
            return;
        }
        // Seven octaves and a part are the whole keyboard: past the middle between them it is meant.
        const whole = octaves > (Math.floor(MOST_OCTAVES) + MOST_OCTAVES) / 2 ? MOST_OCTAVES : Math.round(octaves);
        const count = Math.max(octavesFor(place.lowest, place.highest), whole);
        this.showKeys(Math.round(count * OCTAVE) === whitesOf(from) ? shifted(from, by) : octaveRange(count, place.lowest, place.highest));
    }

    /** The musician's keys: «Авто» goes off if they are others. */
    private showKeys(range: KeyRange): void {
        if (range.low !== this.shownRange.low || range.high !== this.shownRange.high) {
            this.auto = false;
            this.shownRange = range;
            this.own = range;
        }
    }

    report(): ZoomReport | null {
        const place = this.place;
        if (place === null || this.height <= 0) {
            return null;
        }
        const bars = Math.round(this.bars);
        const octaves = whitesOf(this.shownRange) / OCTAVE;
        const same = (range: KeyRange): boolean => range.low === this.shownRange.low;
        return {
            bars,
            octaves,
            auto: this.auto,
            timeIn: bars > 1,
            timeOut: bars < this.mostBars(place),
            keysIn: octaves > octavesFor(place.lowest, place.highest),
            keysOut: octaves < MOST_OCTAVES,
            lower: !same(octaveAside(this.shownRange, false)),
            higher: !same(octaveAside(this.shownRange, true)),
        };
    }

    /** The musician's number of bars, from one to the most there may be. */
    private barsTo(bars: number): void {
        const within = Math.min(this.mostBars(this.place!), Math.max(1, bars));
        if (Math.abs(within - this.bars) > ROUNDING) {
            if (this.auto) {
                const { ownLowest, ownHighest } = this.place!;
                this.own = octaveRange(octavesFor(ownLowest, ownHighest), ownLowest, ownHighest);
            }
            this.auto = false;
            this.bars = within;
        }
    }

    private mostBars(place: Place): number {
        return Math.max(MOST_BARS, place.whole ? 0 : Math.ceil((place.span.end - place.span.start) / place.barTicks));
    }
}
