// The rows of the draft's sheet (kit «Полка», «Дорожки»; canvas B-11, DR-21…DR-23; brief 4.10.6): where the sound is in a
// row, which clef is in force at the sheet's left edge, and how the sheet follows the sound and waits for a hand. Free of
// the DOM, so Node tests it (tests/shared/draft-rows.test.mjs); draft-strip.ts measures, draft-sheet.ts draws.

/** Where a tick stands: its x in the row and the line of notes (0 but in plain notes, which have several). */
export interface Anchor {
    tick: number;
    x: number;
    line: number;
}

/** Where the sound stands at `tick`: between the notes before and after it, on a line's last stretch up to its end. */
export function soundAt(anchors: readonly Anchor[], ends: readonly number[], tick: number): { x: number; line: number } | null {
    const next = anchors.findIndex((anchor) => anchor.tick > tick);
    const after = next < 0 ? anchors.at(-1) : anchors[next];
    const before = anchors[(next < 0 ? anchors.length - 1 : next) - 1] ?? anchors[0];
    if (after === undefined || before === undefined) {
        return null;
    }
    const share = after.tick > before.tick ? Math.min(1, Math.max(0, (tick - before.tick) / (after.tick - before.tick))) : 0;
    const to = after.line === before.line ? after.x : ends[before.line] ?? before.x;
    return share === 1 ? { x: after.x, line: after.line } : { x: before.x + (to - before.x) * share, line: before.line };
}

/** A stretch of what sounds that one row is heard in: the row's ticks, and where they begin in the sound. One alone is one turn. */
export interface Turn {
    variant: string;
    onset: number;
    end: number;
    at: number;
}

/** Whose turn it is at the sound's `tick`, and the tick of that row: past the last one its end. */
export function turnAt(turns: readonly Turn[], tick: number): { variant: string; tick: number } | null {
    const turn = turns.filter((each) => each.at <= tick).at(-1) ?? turns[0];
    return turn === undefined ? null : { variant: turn.variant, tick: Math.min(turn.end, turn.onset + Math.max(0, tick - turn.at)) };
}

/** How many of the player's words may still be of the place it was at before it was led to another. */
const LATE_WORDS = 5;
/** Nearer than this to where the sound was led a word is of it, in ticks: a quarter. */
const NEAR = 480;

/** The player led to another place (a comparison begins or ends) tells where it was once or twice more: those words are not of the new turns. */
export class Arrival {
    private to: number | null = null;
    private left = 0;

    /** The sound goes on from `tick`. */
    expect(tick: number): void {
        this.to = tick;
        this.left = LATE_WORDS;
    }

    /** Whether the player's word `tick` is to be shown. */
    takes(tick: number): boolean {
        if (this.to !== null && Math.abs(tick - this.to) > NEAR && this.left > 0) {
            this.left -= 1;
            return false;
        }
        this.to = null;
        return true;
    }
}

/** Which of a staff's clefs is in force where the sheet's notes begin, `edge`: the last one gone past it, else the first. */
export function clefInForce(clefs: readonly number[], edge: number): number {
    return Math.max(0, clefs.filter((x) => x < edge).length - 1);
}

/** The part of the sheet the notes are seen in: from the clef that stands at its left to its right edge, in the row's x. */
export interface Room {
    from: number;
    to: number;
}

/** The room of a sheet `width` wide led `scroll` to the side, its notes `side` from its edges and the clef that stands `stand` wide over them. */
export function roomAt(scroll: number, width: number, side: number, stand: number): Room {
    return { from: scroll + stand, to: scroll + width - side };
}

/** Where the sheet is led for the row's x `at` to stand right after the clef; the start of the row shows as it is written, meter and all. */
export function scrollFor(at: number, start: boolean, stand: number): number {
    return start ? 0 : Math.max(0, Math.floor(at - stand));
}

/** Still for this long, the sheet a finger or a flick moved has come to rest, in ms. */
const REST_MS = 200;

/** Whether the sheet goes after the sound (kit, «Прокрутка»): moved by hand while it plays, it waits until the sound is in view again. */
export class Following {
    private moved: number | null = null;

    /** Play is pressed: the sheet goes after the sound at once. */
    restart(): void {
        this.moved = null;
    }

    /** A finger or a flick moves the sheet. */
    byHand(now: number): void {
        this.moved = now;
    }

    /** The sheet moves: on after a finger let it go, it is a flick still. */
    scrolled(now: number): void {
        if (this.moved !== null && now - this.moved < REST_MS) {
            this.moved = now;
        }
    }

    /** Where the notes' room should begin for the sound at `x` to be seen, its bar beginning at `bar`; null: stay. */
    target(x: number, bar: number, room: Room, now: number): number | null {
        const seen = x >= room.from && x <= room.to;
        if (this.moved !== null) {
            if (seen && now - this.moved >= REST_MS) {
                this.moved = null;
            }
            return null;
        }
        return seen ? null : bar;
    }
}
