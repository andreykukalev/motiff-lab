// The chords an accompaniment of the draft's sheet stands on, over its bars (canvas B-50…B-52; brief 4.10.25): the app's guess, so in
// a dashed frame; a bar that is silent says so. In a try each is a button, by which that bar's chord changes in this try alone.
import type { SheetPress, SheetRow } from "./draft-sheet.js";
import { element } from "./draft-elements.js";
import type { Strip } from "./draft-strip.js";

/** A bar's chord: its sign, or in words that the bar is silent. */
export interface ChordSign {
    sign: string;
    silent: boolean;
    /** What VoiceOver says of it. */
    spoken: string;
}

/** A bar's chord touched, the bar counted from 0, and where its sign is in the window: the app's window stands at it. */
export interface ChordAt {
    variant: string;
    bar: number;
    left: number;
    top: number;
    width: number;
    height: number;
}

/** The band of a row's chords, each where its bar begins; none for a row without them. */
export function chordBand(row: SheetRow, strip: Strip, side: number, pressed: (press: SheetPress) => void): HTMLElement[] {
    if (row.chords.length === 0) return [];
    const band = element("div", "chords");
    row.chords.forEach((chord, bar) => {
        const place = strip.bars[bar];
        if (place === undefined) return;
        const sign = element(row.offer ? "span" : "button", chord.silent ? "chord silent" : "chord");
        const words = element("span", "sign");
        words.textContent = chord.sign;
        sign.append(words);
        sign.setAttribute("aria-label", chord.spoken);
        if (row.offer) sign.setAttribute("role", "img");
        else sign.addEventListener("click", () => {
            const { left, top, width, height } = sign.getBoundingClientRect();
            pressed({ chord: { variant: row.variant, bar, left, top, width, height } });
        });
        sign.style.left = `${side + place.left}px`;
        // One wider than its bar, in large words, never covers the next one's.
        sign.style.maxWidth = `${place.right - place.left}px`;
        band.append(sign);
    });
    return [band];
}
