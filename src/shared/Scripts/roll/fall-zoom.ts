// How much the falling notes show (behavior.md, part 9; kit rules, «Падающие ноты»; canvas IN-05 to IN-08): whole bars in the
// view's height and whole octaves across it, which the row over the lanes says in words. Each opening begins with two bars
// and five octaves, or as many as the place's notes need, those notes in their middle; after that only the musician's − or +
// or pinch changes the numbers. FallZoom is the one owner of it all. Pure, so Node tests it.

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
    whole: boolean;
}

/** What is in view, for the controls Swift draws: how many bars and octaves, and which steps are left. */
export interface ZoomReport {
    bars: number;
    octaves: number;
    timeIn: boolean;
    timeOut: boolean;
    keysIn: boolean;
    keysOut: boolean;
    lower: boolean;
    higher: boolean;
}

/** A step of a control: a bar fewer or more, an octave fewer or more, the keys an octave lower or higher. */
export type ZoomStep = "timeIn" | "timeOut" | "keysIn" | "keysOut" | "lower" | "higher";

/** What each opening begins with (behavior.md, part 9: «При открытии видно 2 такта и 5 октав»). */
const OPENING_BARS = 2;
const OPENING_OCTAVES = 5;
/** The most bars the steps go to, or the whole of a longer place that is chosen. */
const MOST_BARS = 16;

export class FallZoom {
    private place: Place | null = null;
    private height = 0;
    /** The bars in view: whole, but while two fingers are spreading them. */
    private bars = OPENING_BARS;
    private shownRange: KeyRange = octaveRange(OPENING_OCTAVES, 60, 60);
    /** The keys the musician chose, which the view goes back to from notes that needed others (E-fall-19); none before that. */
    private own: KeyRange | null = null;

    /** Pixels a tick; 0 before there is a place and a height. */
    get scale(): number {
        return this.place === null ? 0 : this.height / (this.bars * this.place.barTicks);
    }

    get range(): KeyRange {
        return this.shownRange;
    }

    /** The lanes open: what the musician set the last time is not remembered. */
    open(): void {
        this.bars = OPENING_BARS;
        this.own = null;
    }

    /** Shows a place, or none. */
    show(place: Place | null): void {
        this.place = place;
        if (place !== null) {
            const { lowest, highest } = place;
            this.bars = Math.min(this.bars, this.mostBars(place));
            this.shownRange = this.own === null
                ? octaveRange(Math.max(OPENING_OCTAVES, octavesFor(lowest, highest)), lowest, highest)
                : rangeFor(this.own, lowest, highest);
        }
    }

    /** The lanes' height, from the line of the sound to the view's top. */
    resize(height: number): void {
        this.height = height;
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

    /** The musician's keys, if they are others. */
    private showKeys(range: KeyRange): void {
        if (range.low !== this.shownRange.low || range.high !== this.shownRange.high) {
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
        this.bars = Math.min(this.mostBars(this.place!), Math.max(1, bars));
    }

    private mostBars(place: Place): number {
        return Math.max(MOST_BARS, place.whole ? 0 : Math.ceil((place.span.end - place.span.start) / place.barTicks));
    }
}
