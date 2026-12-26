// How much the falling notes show (brief 4.4.9; kit rules, «Падающие ноты», «Масштаб»; canvas IN-05 to IN-08): the time in
// the view's height and the keys across it. While «Авто» is on, the place fits both by itself: another place, a turn of the
// iPad and another size of the view fit them anew. The musician's own − or + or pinch switches it off, and from then on
// nothing but the next one changes them; another place only moves the keys to hold its notes. FallZoom is the one owner of
// it all. Pure, so Node tests it.

import type { Span } from "../playback/playback-model.js";
import { FEWEST_WHITES, type KeyRange, MOST_WHITES, openingRange, rangeFor, rangeOf, shifted, whitesOf } from "./fall-keys.js";

/**
 * The place the view shows: its stretch of time, a bar's length in it and the ends of its notes' pitches; `once` for the
 * piece itself, with no place chosen, which has nothing to show whole.
 */
export interface Place {
    span: Span;
    barTicks: number;
    lowest: number;
    highest: number;
    once: boolean;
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

/** A step of a control: the notes longer or shorter, the keys wider or narrower, the keys lower or higher, «Авто». */
export type ZoomStep = "timeIn" | "timeOut" | "keysIn" | "keysOut" | "lower" | "higher" | "auto";

/** The bars in view the steps stop at; past the last each step doubles them. */
const BAR_STEPS = [0.5, 1, 2, 3, 4, 6, 8, 12, 16];
const MOST_BARS = 16;
/** The bars «Авто» shows of a piece with no place chosen (canvas IN-08). */
const PIECE_BARS = 2;
/** The largest scale, in pixels a tick: a sixteenth takes two touch targets and more. */
const LARGEST_SCALE = 1;
const OCTAVE = 7;
const TICKS_PER_SIXTEENTH = 120;

/**
 * The scale «Авто» gives a stretch of time in a view this high: the whole of it, from the line of the sound to the top. A
 * place so long that its sixteenths would be lower than `sixteenth` pixels opens from its start with as much as goes in at
 * that, and the rest comes down (the plan of 1.30, our rule until Andrei says otherwise): this function is the whole rule.
 */
export function autoScale(height: number, span: Span, sixteenth: number): number {
    return Math.min(LARGEST_SCALE, Math.max(height / (span.end - span.start), sixteenth / TICKS_PER_SIXTEENTH));
}

export class FallZoom {
    private place: Place | null = null;
    private height = 0;
    private shownScale = 0;
    private shownRange: KeyRange = openingRange(60, 60);
    private auto = true;

    /** `sixteenth` is the lowest «Авто» lets a sixteenth be, in pixels. */
    constructor(private readonly sixteenth: () => number) {}

    /** Pixels a tick; 0 before there is a place and a height. */
    get scale(): number {
        return this.shownScale;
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
            this.shownRange = rangeFor(this.shownRange, place.lowest, place.highest);
        }
    }

    /** The lanes' height, from the line of the sound to the view's top. */
    resize(height: number): void {
        this.height = height;
        if (this.auto) {
            this.fit();
        }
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
            case "auto":
                this.auto = true;
                this.fit();
                break;
        }
    }

    /** The musician's scale, within the most and the least the view shows. */
    scaleTo(scale: number): void {
        this.auto = false;
        this.shownScale = Math.min(LARGEST_SCALE, Math.max(this.smallestScale(), scale));
    }

    /** The musician's number of white keys, round those in view. */
    keysTo(whites: number, from: KeyRange = this.shownRange): void {
        this.auto = false;
        this.shownRange = rangeOf(from, whites);
    }

    shift(whites: number, from: KeyRange = this.shownRange): void {
        this.auto = false;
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
            auto: this.auto,
            timeIn: this.shownScale < LARGEST_SCALE,
            timeOut: this.shownScale > this.smallestScale() * 1.001,
            keysIn: whites > FEWEST_WHITES,
            keysOut: whites < MOST_WHITES,
            lower: !same(shifted(this.shownRange, -1)),
            higher: !same(shifted(this.shownRange, 1)),
        };
    }

    /** What «Авто» gives the place in the view as it is. */
    private fit(): void {
        if (this.place === null) {
            return;
        }
        this.shownRange = openingRange(this.place.lowest, this.place.highest);
        if (this.height > 0) {
            const { once, barTicks, span } = this.place;
            this.shownScale = once ? Math.min(LARGEST_SCALE, this.height / (PIECE_BARS * barTicks)) : autoScale(this.height, span, this.sixteenth());
        }
    }

    private bars(): number {
        return this.height / (this.shownScale * this.place!.barTicks);
    }

    /** The next number of bars to show, past the one shown by more than its rounding. */
    private nextBars(more: boolean): number {
        const now = this.bars();
        return more
            ? BAR_STEPS.find((bars) => bars > now * 1.05) ?? now * 2
            : BAR_STEPS.filter((bars) => bars < now * 0.95).at(-1) ?? BAR_STEPS[0];
    }

    /** Sixteen bars in view, or the whole of a longer place; of a piece with no place chosen never more. */
    private smallestScale(): number {
        const place = this.place;
        return place === null ? 0 : this.height / Math.max(MOST_BARS * place.barTicks, place.once ? 0 : place.span.end - place.span.start);
    }
}
