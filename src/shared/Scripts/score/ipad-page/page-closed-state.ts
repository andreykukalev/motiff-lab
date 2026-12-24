// What Swift closed last on the iPad's score page (page-closed.ts, `closed`, which alone writes it): the notes hidden and
// their stretch. The modules that must not tell a closed note read it (page-head-marks.ts, page-rings.ts,
// page-sounding.ts, page-fingering.ts).
import { standsFor } from "./page-guitar.js";

export const closing: {
    /** The piece's notes hidden and the stretch; null for none. */
    now: { ids: Set<string>; start: number; end: number } | null;
} = { now: null };

/** Whether an engraved note is closed: a note Swift closed, a tied note's later piece of one. */
export function isClosed(id: string): boolean {
    return closing.now !== null && standsFor(id, closing.now.ids);
}
