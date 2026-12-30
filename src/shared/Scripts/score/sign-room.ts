// How far apart the systems stand for the signs by hand over them (kit rules, «Знак своей фразы»: where there is no place, the
// system moves apart; canvas F-25; behavior.md 4.3): a phrase's number, a bookmark's flag and a place's labels keep their places
// over the staff, and the system goes down, whole and on its own line, until none of them lies on what hangs from the system
// above or on the title. DOM-free, so tests/shared reads it; ipad-page/page-sign-room.ts measures, page-rooms.ts moves.
import type { Rect } from "./page-reader.js";

/** A sign where it stands now, over the system it belongs to. */
export interface SignOver {
    system: number;
    box: Rect;
}

/** Less than this is the rounding of boxes read back from the page, in pixels. */
const ROUNDING = 0.5;

/**
 * How much lower than engraved each system has to stand, in pixels, from where the `signs` stand while the systems are
 * lower by `now`: just as much as leaves `clear` between each sign and what is `above` its system there. A system with no sign, or with
 * room for all of them, stands as engraved.
 */
export function roomsFor(signs: readonly SignOver[], above: (system: number) => readonly Rect[], now: readonly number[], clear: number): number[] {
    const rooms = Array.from({ length: Math.max(now.length, ...signs.map(({ system }) => system + 1)) }, () => 0);
    for (const { system, box } of signs) {
        for (const mark of above(system)) {
            if (mark.right > box.left && mark.left < box.right) {
                rooms[system] = Math.max(rooms[system], (now[system] ?? 0) + mark.bottom + clear - box.top);
            }
        }
    }
    return rooms;
}

/** Whether the systems have to stand elsewhere than they do. */
export function otherRooms(wanted: readonly number[], now: readonly number[]): boolean {
    return wanted.some((room, system) => Math.abs(room - (now[system] ?? 0)) > ROUNDING);
}
