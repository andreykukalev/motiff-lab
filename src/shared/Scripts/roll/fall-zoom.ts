// How much the falling notes show (brief 4.4.9): the time in the view's height and the keys across it. Both are the
// musician's: on opening the view takes about two bars and the place's keys, and after that nothing but the musician's own
// step or pinch changes them, not a turn of the iPad and not another place, which only moves the keys to hold its notes.
// FallZoom is the one owner of both. Pure, so Node tests it.

import type { Span } from "../playback/playback-model.js";
import { FEWEST_WHITES, type KeyRange, MOST_WHITES, openingRange, rangeFor, rangeOf, shifted, whitesOf } from "./fall-keys.js";
import { openingScale } from "./fall-scene.js";

/** The place the view shows: its stretch of time, a bar's length in it and the ends of its notes' pitches. */
export interface Place {
    span: Span;
    barTicks: number;
    lowest: number;
    highest: number;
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

/** A step of a control: fewer or more bars, fewer or more octaves, the keys lower or higher, the whole place, the opening's. */
export type ZoomStep = "timeIn" | "timeOut" | "keysIn" | "keysOut" | "lower" | "higher" | "place" | "opening";

/** The bars in view the steps stop at. */
const BAR_STEPS = [0.5, 1, 2, 3, 4, 6, 8, 12, 16];
const MOST_BARS = 16;
/** The largest scale, in pixels a tick: a sixteenth takes two touch targets and more. */
const LARGEST_SCALE = 1;
const OCTAVE = 7;
const TICKS_PER_SIXTEENTH = 120;

export class FallZoom {
    private place: Place | null = null;
    private height = 0;
    private shownScale = 0;
    private shownRange: KeyRange = openingRange(60, 60);
    private choseTime = false;
    private choseKeys = false;

    /** `sixteenth` is the lowest a sixteenth's lane opens at and `gap` the room over it, in pixels. */
    constructor(private readonly lane: () => { sixteenth: number; gap: number }) {}

    /** Pixels a tick; 0 before there is a place and a height. */
    get scale(): number {
        return this.shownScale;
    }

    get range(): KeyRange {
        return this.shownRange;
    }

    /** Shows a place, or none; the first after none is an opening, which starts anew from what the musician did not choose. */
    show(place: Place | null): void {
        const opens = this.place === null;
        this.place = place;
        if (place === null) {
            return;
        }
        if (opens && !this.choseTime) {
            this.shownScale = 0;
        }
        this.shownRange = opens && !this.choseKeys
            ? openingRange(place.lowest, place.highest)
            : rangeFor(this.shownRange, place.lowest, place.highest, this.choseKeys);
        this.openTime();
    }

    /**
     * The lanes' height: the scale stays, and only an opening takes its own from it: one not measured yet, or one still
     * `opening`, whose view is only now given its size, unless the musician chose the scale.
     */
    resize(height: number, opening = false): void {
        if (opening && !this.choseTime && height !== this.height) {
            this.shownScale = 0;
        }
        this.height = height;
        this.openTime();
    }

    step(step: ZoomStep): void {
        const place = this.place;
        if (place === null || this.height <= 0) {
            return;
        }
        switch (step) {
            case "timeIn":
            case "timeOut":
                this.scaleTo(this.height / (this.nextBars(step === "timeOut") * place.barTicks));
                break;
            case "keysIn":
            case "keysOut":
                this.keysTo(whitesOf(this.shownRange) + (step === "keysOut" ? OCTAVE : -OCTAVE));
                break;
            case "lower":
            case "higher":
                this.shift(step === "higher" ? OCTAVE : -OCTAVE);
                break;
            case "place":
                this.scaleTo(this.height / (place.span.end - place.span.start));
                this.shownRange = rangeFor(this.shownRange, place.lowest, place.highest, false);
                break;
            case "opening":
                this.choseTime = false;
                this.choseKeys = false;
                this.shownScale = 0;
                this.shownRange = openingRange(place.lowest, place.highest);
                this.openTime();
                break;
        }
    }

    /** The musician's scale, within the most and the least the view shows. */
    scaleTo(scale: number): void {
        this.choseTime = true;
        this.shownScale = Math.min(LARGEST_SCALE, Math.max(this.smallestScale(), scale));
    }

    /** The musician's number of white keys, round those in view; the keys' place stays theirs from then on. */
    keysTo(whites: number, from: KeyRange = this.shownRange): void {
        this.choseKeys = true;
        this.shownRange = rangeOf(from, whites);
    }

    shift(whites: number, from: KeyRange = this.shownRange): void {
        this.choseKeys = true;
        this.shownRange = shifted(from, whites);
    }

    report(): ZoomReport | null {
        if (this.place === null || this.shownScale <= 0) {
            return null;
        }
        const whites = whitesOf(this.shownRange);
        const same = (range: KeyRange): boolean => range.low === this.shownRange.low;
        return {
            bars: this.bars(),
            octaves: whites / OCTAVE,
            timeIn: this.shownScale < LARGEST_SCALE,
            timeOut: this.shownScale > this.smallestScale() * 1.001,
            keysIn: whites > FEWEST_WHITES,
            keysOut: whites < MOST_WHITES,
            lower: !same(shifted(this.shownRange, -1)),
            higher: !same(shifted(this.shownRange, 1)),
        };
    }

    private bars(): number {
        return this.height / (this.shownScale * this.place!.barTicks);
    }

    /** The next number of bars to show, past the one shown by more than its rounding. */
    private nextBars(more: boolean): number {
        const now = this.bars();
        return more
            ? BAR_STEPS.find((bars) => bars > now * 1.05) ?? Math.max(MOST_BARS, now)
            : BAR_STEPS.filter((bars) => bars < now * 0.95).at(-1) ?? BAR_STEPS[0];
    }

    /** Sixteen bars in view, or the whole of a longer place. */
    private smallestScale(): number {
        const place = this.place;
        return place === null ? 0 : this.height / Math.max(MOST_BARS * place.barTicks, place.span.end - place.span.start);
    }

    private openTime(): void {
        if (this.shownScale > 0 || this.height <= 0 || this.place === null) {
            return;
        }
        const { sixteenth, gap } = this.lane();
        this.shownScale = openingScale(this.height, this.place.barTicks, sixteenth, gap, TICKS_PER_SIXTEENTH);
    }
}
