// The keyboard the notes fall on (brief 4.4.9; kit rules, «Падающие ноты»; canvas IN-05 to IN-08): which keys show and where
// each one stands across the view. Whole octaves show, from C to B; only where the piano ends inside one do they start or
// end on another key. How many there are is fall-zoom.ts's to say, never fewer than the place's notes need. Pure; nothing
// here touches the DOM, so Node tests it.

import { HIGHEST_KEY, LOWEST_KEY, isBlackKey } from "./roll-model.js";

/** The keys shown, both ends white and included, as MIDI pitches. */
export interface KeyRange {
    low: number;
    high: number;
}

/** A key across the view. */
export interface KeyBox {
    pitch: number;
    black: boolean;
    left: number;
    width: number;
}

/** The white keys of an octave. */
export const OCTAVE = 7;
/** A black key's width as a share of a white one's (canvas B-08: 26.1 of 43.46). */
const BLACK_WIDTH = 0.6;

/** The white keys below each pitch class in its octave; a black key counts as the white one under it. */
const WHITES_BELOW = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
const WHITE_CLASSES = [0, 2, 4, 5, 7, 9, 11];

/** The place of a key among the white ones: its own, or for a black key the white key's just below it. */
function whiteIndex(pitch: number): number {
    return Math.floor(pitch / 12) * OCTAVE + WHITES_BELOW[pitch % 12];
}

function whitePitch(index: number): number {
    return Math.floor(index / OCTAVE) * 12 + WHITE_CLASSES[index % OCTAVE];
}

const FIRST_WHITE = whiteIndex(LOWEST_KEY);
const LAST_WHITE = whiteIndex(HIGHEST_KEY);
const MOST_WHITES = LAST_WHITE - FIRST_WHITE + 1;
/** All the piano's keys, in octaves: seven and three white keys more. */
export const MOST_OCTAVES = MOST_WHITES / OCTAVE;

export function whitesOf(range: KeyRange): number {
    return whiteIndex(range.high) - whiteIndex(range.low) + 1;
}

/** `whites` white keys from the one at `first`, moved inside the piano. */
function rangeFrom(first: number, whites: number): KeyRange {
    const low = Math.min(Math.max(first, FIRST_WHITE), LAST_WHITE - whites + 1);
    return { low: whitePitch(low), high: whitePitch(low + whites - 1) };
}

/** The white keys that hold these notes: a black note's both neighbours. */
function holding(lowest: number, highest: number): { first: number; last: number } {
    return {
        first: Math.max(FIRST_WHITE, whiteIndex(lowest)),
        last: Math.min(LAST_WHITE, whiteIndex(highest) + (isBlackKey(highest) ? 1 : 0)),
    };
}

/** The C at or below a white key, or the piano's first key. */
function octaveFrom(white: number): number {
    return Math.max(FIRST_WHITE, Math.floor(white / OCTAVE) * OCTAVE);
}

/** The fewest whole octaves that hold these notes, which is what «Авто» shows. */
export function octavesFor(lowest: number, highest: number): number {
    const { first, last } = holding(lowest, highest);
    return Math.min(MOST_OCTAVES, Math.ceil((last - octaveFrom(first) + 1) / OCTAVE));
}

/** So many whole octaves from a C, `octaves` no fewer than hold these notes: the notes as near their middle as that lets. */
export function octaveRange(octaves: number, lowest: number, highest: number): KeyRange {
    const { first, last } = holding(lowest, highest);
    const whites = Math.min(MOST_WHITES, Math.round(octaves * OCTAVE));
    let best = rangeFrom(octaveFrom(first), whites);
    const aside = (range: KeyRange): number => Math.abs(first - whiteIndex(range.low) - (whiteIndex(range.high) - last));
    for (let from = octaveFrom(first); from + whites > last && from + OCTAVE > FIRST_WHITE; from -= OCTAVE) {
        const range = rangeFrom(from, whites);
        if (aside(range) < aside(best)) {
            best = range;
        }
    }
    return best;
}

/** The musician's octaves for another place's notes: the same keys while they hold them, else as many octaves, or as many as they need. */
export function rangeFor(range: KeyRange, lowest: number, highest: number): KeyRange {
    const { first, last } = holding(lowest, highest);
    return whiteIndex(range.low) <= first && whiteIndex(range.high) >= last
        ? range
        : octaveRange(Math.max(whitesOf(range) / OCTAVE, octavesFor(lowest, highest)), lowest, highest);
}

/** The same number of keys about `by` white keys higher (or lower): from the nearest C, or up to an end of the piano. */
export function shifted(range: KeyRange, by: number): KeyRange {
    const whites = whitesOf(range);
    const from = whiteIndex(range.low) + by;
    const ends = from <= FIRST_WHITE || from + whites > LAST_WHITE;
    return rangeFrom(ends ? from : Math.round(from / OCTAVE) * OCTAVE, whites);
}

/** The same number of keys from the next C higher or lower, or up to the piano's end where there is none. */
export function octaveAside(range: KeyRange, higher: boolean): KeyRange {
    const from = whiteIndex(range.low) / OCTAVE;
    return rangeFrom((higher ? Math.floor(from) + 1 : Math.ceil(from) - 1) * OCTAVE, whitesOf(range));
}

/** The keys laid across a stretch of the view. */
export class KeyLayout {
    /** A white key's width. */
    readonly white: number;
    readonly boxes: readonly KeyBox[];
    private readonly first: number;

    constructor(readonly range: KeyRange, readonly left: number, readonly right: number) {
        this.first = whiteIndex(range.low);
        this.white = (right - left) / whitesOf(range);
        this.boxes = Array.from({ length: range.high - range.low + 1 }, (_, step) => this.box(range.low + step));
    }

    holds(pitch: number): boolean {
        return pitch >= this.range.low && pitch <= this.range.high;
    }

    /** The middle of a key: a black one's stands on the line between its white neighbours, as the canvas draws it. */
    centre(pitch: number): number {
        return this.left + (whiteIndex(pitch) - this.first + (isBlackKey(pitch) ? 1 : 0.5)) * this.white;
    }

    /** The key whose middle is nearest to `x`. */
    nearest(x: number): number {
        return this.boxes.reduce((near, { pitch }) => Math.abs(this.centre(pitch) - x) < Math.abs(this.centre(near) - x) ? pitch : near, this.range.low);
    }

    /** The key under a point of the keyboard; `upper` where the black keys reach. */
    keyAt(x: number, upper: boolean): number | undefined {
        const under = (black: boolean) => this.boxes.find((key) => key.black === black && x >= key.left && x < key.left + key.width)?.pitch;
        return (upper ? under(true) : undefined) ?? under(false);
    }

    private box(pitch: number): KeyBox {
        const black = isBlackKey(pitch);
        const width = black ? this.white * BLACK_WIDTH : this.white;
        return { pitch, black, left: this.centre(pitch) - width / 2, width };
    }
}
