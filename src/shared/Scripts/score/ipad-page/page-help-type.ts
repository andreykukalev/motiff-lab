// How large the reading help is over the notes (canvas IN-28, IN-29, B-43; instruction of 29 Dec, part 8): the names and digits at
// the notes (page-head-marks.ts) and the count (page-count.ts) grow and shrink with the notes, and stay readable on small ones.
import { token } from "../../layout/tokens.js";

const measured = (name: string): number => Number.parseFloat(token(`polka-measure-help-${name}`)) || 0;

/** The size of a name, a suggested digit or a beat's number over notes with this staff `space`, in pixels: `score-help`'s own at the kit's notes. */
export function helpSize(space: number): number {
    return scaled(typeSize("score-help"), space);
}

/** The size of the musician's own digit, as `helpSize`. */
export function ownDigitSize(space: number): number {
    return scaled(typeSize("hand-digit"), space, "own-least");
}

/** The size of a syllable between the beats, as `helpSize`. */
export function betweenSize(space: number): number {
    return scaled(measured("count-between"), space);
}

function typeSize(name: string): number {
    return Number(/([\d.]+)px/.exec(token(`polka-type-${name}`))?.[1] ?? 0);
}

function scaled(own: number, space: number, least = "least"): number {
    return Math.max(measured(least), own * space / (measured("space") || 1));
}
