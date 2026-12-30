// «Знаки» (canvas IN-31), where a sign is as a picture and as a touch: what of the notes round a sign its picture shows,
// and which sign a tap means. Pure; the page finds the signs and draws (ipad-page/page-signs.ts).
import type { Rect } from "./page-reader.js";

/** What is cut out of the notes for a picture, and how many times larger the picture is than the notes. */
export interface SignCut {
    left: number;
    top: number;
    width: number;
    height: number;
    zoom: number;
}

/** How much of the notes shows round a sign, in staff spaces: enough to see the lines or the notehead it stands by. */
const ROUND = 1.5;

/** The most a picture is larger than the notes, and the least it is smaller: a long slur or bracket shows its start. */
const LARGEST = 1.6;
const SMALLEST = 0.5;

/** The notes round a sign's `box` for a picture of at most `most`; `space` is the notes' staff space. */
export function cutRound(box: Rect, space: number, most: { width: number; height: number }): SignCut {
    const round = ROUND * space;
    const [width, height] = [box.right - box.left + 2 * round, box.bottom - box.top + 2 * round];
    const zoom = Math.max(SMALLEST, Math.min(LARGEST, most.width / width, most.height / height));
    const [shownWidth, shownHeight] = [Math.min(width, most.width / zoom), Math.min(height, most.height / zoom)];
    return { left: box.left - round, top: box.top - round, width: shownWidth, height: shownHeight, zoom };
}

/**
 * The sign a tap at (`x`, `y`) means: the smallest whose box, no side less than a touch target (`reach` its half), the tap
 * is in. One both wide and tall, a slur or a bracket, has other notes in its box, so it is meant only by its own ink,
 * `reach` over or under the tap at most (`inks`). null when the tap means none.
 */
export function signUnder<Sign extends { box: Rect; sign: unknown }>(
    signs: readonly Sign[],
    x: number,
    y: number,
    reach: number,
    inks: (sign: Sign["sign"], x: number, y: number) => boolean,
): Sign | null {
    const hits = signs.filter(({ box, sign }) => {
        const [halfWidth, halfHeight] = [(box.right - box.left) / 2, (box.bottom - box.top) / 2];
        const near = Math.abs(x - box.left - halfWidth) <= Math.max(halfWidth, reach) && Math.abs(y - box.top - halfHeight) <= Math.max(halfHeight, reach);
        if (!near || halfWidth <= reach || halfHeight <= reach / 2) {
            return near;
        }
        return Array.from({ length: 2 * reach + 1 }, (_, step) => y - reach + step).some((at) => inks(sign, x, at));
    });
    const away = ({ box }: Sign): number => Math.hypot(x - (box.left + box.right) / 2, y - (box.top + box.bottom) / 2);
    const large = ({ box }: Sign): boolean => box.right - box.left > 2 * reach;
    return [...hits].sort((one, other) => Number(large(one)) - Number(large(other)) || away(one) - away(other))[0] ?? null;
}
