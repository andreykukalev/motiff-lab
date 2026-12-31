// The stretch of a recording beside the draft (canvas DR-12; brief 4.10.8), in ms: its edges moved within what the wave shows. Free of the
// DOM, so Node tests it (tests/shared/draft-stretch.test.mjs); draft-beside.ts draws.

export interface Stretch {
    from: number;
    to: number;
}

export type Edge = keyof Stretch;

/** The edges come no nearer than this, and one press of a button moves one as far (the recording's own step). */
export const STEP_MS = 100;

/** The stretch with `edge` at `at`: within `shown` and a step from the other edge, which stays. */
export function moved(stretch: Stretch, edge: Edge, at: number, shown: Stretch): Stretch {
    const kept = Math.round(at);
    return edge === "from"
        ? { from: Math.max(shown.from, Math.min(kept, stretch.to - STEP_MS)), to: stretch.to }
        : { from: stretch.from, to: Math.min(shown.to, Math.max(kept, stretch.from + STEP_MS)) };
}

/** Whether `answer` is of an earlier one of the changes `told`, the latest last: a later one is still on its way, and the sheet keeps that. */
export function outrun(told: Stretch[], answer: Stretch | null): boolean {
    const last = told[told.length - 1];
    const same = (one: Stretch | undefined): boolean => one !== undefined && one.from === answer?.from && one.to === answer.to;
    return told.some(same) && !same(last);
}

/** Where a moment stands in what the wave shows, from 0 to 1. */
export function shareOf(at: number, shown: Stretch): number {
    return Math.min(1, Math.max(0, (at - shown.from) / Math.max(1, shown.to - shown.from)));
}

/** «0:12,4»: a moment as its edge says it, in the reader's own numerals. */
export function clock(at: number): string {
    const tenths = Math.floor(at / 100);
    const seconds = ((tenths % 600) / 10).toLocaleString(undefined, { minimumIntegerDigits: 2, minimumFractionDigits: 1, maximumFractionDigits: 1 });
    return `${Math.floor(tenths / 600)}:${seconds}`;
}
