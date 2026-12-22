// How a bar address is written on the screen (kit «Полка», «Такты числами», Andrei 22.12): numerals alone, the same in
// every language. The page's copy of Swift's `barsSpan` (src/ipad/App/MotiffLab/Platform/BarBeat.swift), for the words
// the page itself writes (a dragged boundary's, phrase-signs.ts); what Swift writes it sends as text. Pure.

/**
 * A stretch of bars: «5–8», one bar «8.», from a pickup (bar 0) «0.3–4» with the beat the pickup starts in, counted as
 * in its full bar; the pickup alone «0.», and «0–4» where that beat is not known.
 */
export function barsSpan(first: number, last: number, pickupBeat: number | null): string {
    if (first === last) {
        return `${first}.`;
    }
    const start = first === 0 && pickupBeat !== null ? `${first}.${pickupBeat}` : String(first);
    return `${start}–${last}`;
}
