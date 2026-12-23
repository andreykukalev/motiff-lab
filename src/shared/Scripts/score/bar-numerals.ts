// How a bar address is written on the screen (kit «Полка», «Такты числами», Andrei 22.12 and 23.12): numerals alone, the
// same in every language. The page's copy of Swift's `BarSpan` (src/ipad/App/MotiffLab/Platform/BarSpan.swift), for the
// words the page itself writes (a dragged boundary's, phrase-signs.ts); what Swift writes it sends as text. The cases
// all the copies answer alike: tests/contracts/bar-text.json. Pure.

/** A bar as an address needs it. */
export interface NumberedBar {
    /** Its start, in ticks. */
    at: number;
    /** The number printed on it; 0 for a pickup. */
    bar: number;
    /** The ticks of one beat. */
    beat: number;
    /** The ticks of its full bar that come before it starts: none but for a pickup. */
    lead: number;
}

/** The parts of a beat that have a sign: how many of how many, from the least to the largest. */
const PARTS: readonly (readonly [of: number, count: number, sign: string])[] = [
    [1, 8, "⅛"], [1, 6, "⅙"], [1, 4, "¼"], [1, 3, "⅓"], [3, 8, "⅜"], [1, 2, "½"], [5, 8, "⅝"], [2, 3, "⅔"], [3, 4, "¾"], [5, 6, "⅚"], [7, 8, "⅞"],
];

/**
 * The stretch from `start` to `end` as the screen writes it: «0.3–4.2», «4.3–8», one bar «8.», one beat «4.2», an edge
 * between two beats with its fraction «4.2½–8». A bar's first beat is not written, an end on a beat is the last beat
 * inside, and a stretch that ends with its bar, or with the piece (`pieceEnd`), ends with the bar's number alone; "" while
 * `bars` (in time order) do not hold it.
 */
export function stretchSpan(bars: readonly NumberedBar[], start: number, end: number, pieceEnd: number | null): string {
    const first = bars.filter((bar) => bar.at <= start).at(-1);
    const last = bars.filter((bar) => bar.at < end).at(-1);
    if (first === undefined || last === undefined) {
        return "";
    }
    const starts = start === first.at;
    const ends = end >= Math.min(bars[bars.indexOf(last) + 1]?.at ?? Infinity, pieceEnd ?? Infinity);
    const within = first === last;
    if (within && starts && ends) {
        return `${first.bar}.`;
    }
    const from = placeOf(first, start);
    const to = endOf(last, end, ends);
    if (within && to.part === "" && to.beat === from.beat) {
        return written(first, from);
    }
    // The bar alone says its start, but for a pickup, which starts inside its full bar.
    const opening = starts && !within && first.lead === 0 ? String(first.bar) : written(first, from);
    return `${opening}–${ends && !within ? last.bar : written(last, to)}`;
}

interface BeatPlace {
    beat: number;
    /** The sign of the part of the beat that has passed; "" on the beat. */
    part: string;
}

function written(bar: NumberedBar, place: BeatPlace): string {
    return `${bar.bar}.${place.beat}${place.part}`;
}

function placeOf(bar: NumberedBar, tick: number): BeatPlace {
    const offset = tick - bar.at + bar.lead;
    return { beat: Math.floor(offset / bar.beat) + 1, part: partOf(offset % bar.beat, bar.beat) };
}

/** Where a stretch ends: the last beat inside it, or between two beats the position itself; `whole` when its bar or the piece ends there. */
function endOf(bar: NumberedBar, end: number, whole: boolean): BeatPlace {
    const offset = end - bar.at + bar.lead;
    const beat = Math.ceil(offset / bar.beat);
    return { beat, part: whole ? "" : partOf(offset % bar.beat, bar.beat) };
}

/** The sign of the part of a beat passed at `offset`: the exact one, else the nearest inside the beat; "" on the beat. */
function partOf(offset: number, beat: number): string {
    if (offset <= 0) {
        return "";
    }
    // Whole numbers: every part's count divides 24.
    const away = ([of, count]: (typeof PARTS)[number]): number => Math.abs(offset * count - of * beat) * (24 / count);
    return PARTS.reduce((near, part) => (away(part) < away(near) ? part : near))[2];
}
