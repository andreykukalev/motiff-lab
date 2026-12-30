// Notes and bars packed as music-core's `roll` answer packs them, for the tests of the falling notes.

import { RollModel } from "../../src/shared/wwwroot/js/roll/roll-model.js";

/** Four bars of 4/4 from bar 1, as [onset, length, number]. */
const BARS = [[0, 1920, 1], [1920, 1920, 2], [3840, 1920, 3], [5760, 1920, 4]];

/** The packed answer of notes given as { id, onset, length, pitch, hand } and bars as [onset, length, number]. */
export function packed(notes, bars = BARS) {
    return {
        ids: notes.map((note, index) => note.id ?? `n${index}`),
        notes: notes.flatMap((note) => [note.onset, note.length, note.pitch, 0, 1, note.hand ?? 2, 0]),
        names: notes.map((note) => note.name ?? ""),
        bars: bars.flatMap(([onset, length, number]) => [onset, length, 480, number]),
    };
}

export function rollOf(notes, bars) {
    return RollModel.fromPayload(packed(notes, bars));
}
