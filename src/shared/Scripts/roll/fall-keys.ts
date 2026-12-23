// The keyboard the notes fall on (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на клавиши»; canvas
// B-08): which keys show and where each one stands across the view. The keys shown run from a white key to a white key.
// How many there are is the musician's (they never change by themselves but to hold a place's notes); on opening they hold
// the place's notes with a little room, never fewer than the canvas draws, so a key is never wider than there. The same
// keys show in both orientations. Pure; nothing here touches the DOM, so Node tests it.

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

/** How many white keys show on opening at least: the canvas's (B-08, 26 from great C to g²). */
export const OPENING_WHITES = 26;
/** The fewest white keys the musician may leave: an octave. */
export const FEWEST_WHITES = 8;
/** A black key's width as a share of a white one's (canvas B-08: 26.1 of 43.46). */
const BLACK_WIDTH = 0.6;

/** The white keys below each pitch class in its octave; a black key counts as the white one under it. */
const WHITES_BELOW = [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5, 6];
const WHITE_CLASSES = [0, 2, 4, 5, 7, 9, 11];

/** The place of a key among the white ones: its own, or for a black key the white key's just below it. */
function whiteIndex(pitch: number): number {
    return Math.floor(pitch / 12) * 7 + WHITES_BELOW[pitch % 12];
}

function whitePitch(index: number): number {
    return Math.floor(index / 7) * 12 + WHITE_CLASSES[index % 7];
}

const FIRST_WHITE = whiteIndex(LOWEST_KEY);
const LAST_WHITE = whiteIndex(HIGHEST_KEY);
export const MOST_WHITES = LAST_WHITE - FIRST_WHITE + 1;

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

/**
 * The keys shown on opening: from the C or F at or below the lowest note, a white key more at a time on the side with less
 * room, until there are as many as the canvas shows.
 */
export function openingRange(lowest: number, highest: number): KeyRange {
    const notes = holding(lowest, highest);
    let { first, last } = notes;
    while (first > FIRST_WHITE && first % 7 !== 0 && first % 7 !== 3) {
        first--;
    }
    while (last - first + 1 < OPENING_WHITES) {
        if (last < LAST_WHITE && (last - notes.last <= notes.first - first || first === FIRST_WHITE)) {
            last++;
        } else {
            first--;
        }
    }
    return { low: whitePitch(first), high: whitePitch(last) };
}

/**
 * The keys for another place's notes: the same while they hold them, else as many keys moved the least that does. Where so
 * many cannot hold them, the opening's keys, or with `chosen` (the musician set how many) as many round the notes' middle.
 */
export function rangeFor(range: KeyRange, lowest: number, highest: number, chosen: boolean): KeyRange {
    const { first, last } = holding(lowest, highest);
    const whites = whitesOf(range);
    if (last - first + 1 > whites) {
        return chosen ? rangeFrom(Math.round((first + last - whites + 1) / 2), whites) : openingRange(lowest, highest);
    }
    const now = whiteIndex(range.low);
    return rangeFrom(Math.max(Math.min(now, first), last - whites + 1), whites);
}

/** The musician's number of white keys, round the middle of those shown now. */
export function rangeOf(range: KeyRange, whites: number): KeyRange {
    const count = Math.min(MOST_WHITES, Math.max(FEWEST_WHITES, Math.round(whites)));
    return rangeFrom(whiteIndex(range.low) + Math.round((whitesOf(range) - count) / 2), count);
}

/** The same number of keys, `by` white keys higher (or lower). */
export function shifted(range: KeyRange, by: number): KeyRange {
    return rangeFrom(whiteIndex(range.low) + by, whitesOf(range));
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
