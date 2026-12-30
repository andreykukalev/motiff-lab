// Where the sheet goes when the view shows another place of the same notes (behavior.md, part 10, «Движение»): the next page,
// half of it, another place. What is seen before and after are two pictures on one film, which passes the screen: up to a
// screen away they lie as in the notes, farther the new one comes right after the old, from the side one goes to. Pressed again on
// the way, a third is laid on, and back goes to the one that is there. No DOM: score/ipad-page/page-travel.ts draws it.

export interface Point {
    x: number;
    y: number;
}

export interface Room {
    width: number;
    height: number;
}

/** What the view shows: its first page while the pages turn (0 in «Лентой»), how far it is scrolled, and how far down the screen the next page's top half reaches over it; null for none. */
export interface Standing {
    view: number;
    top: number;
    half: number | null;
}

/** The part of the screen that changes, down the screen. */
export interface Band {
    top: number;
    bottom: number;
}

/** A picture on the film: what it shows, where it lies, and the run of pictures that lie by it as in the notes. */
export interface Sheet {
    key: string;
    at: Point;
    run: number;
}

/** Nearer than this nothing went anywhere, in pixels. */
const STILL_PX = 1;

/** Which way the sheet goes from `was` to `now`, and how far; null where it stands. */
export function stepOf(was: Standing, now: Standing, room: Room): Point | null {
    if (was.view !== now.view) {
        return { x: Math.sign(now.view - was.view) * room.width, y: 0 };
    }
    if ((was.half === null) !== (now.half === null)) {
        return { x: now.half === null ? -room.width : room.width, y: 0 };
    }
    const down = now.top - was.top;
    return Math.abs(down) < STILL_PX ? null : { x: 0, y: Math.sign(down) * Math.min(Math.abs(down), room.height) };
}

/** What of the screen changes: with the next page's top half coming or going its part alone, with the rest of that page the rest; else all. */
export function bandOf(was: Standing, now: Standing, room: Room): Band {
    if (was.view === now.view && (was.half === null) !== (now.half === null)) {
        return { top: 0, bottom: was.half ?? now.half ?? room.height };
    }
    if (was.half !== null && now.half === null && now.view === was.view + 1 && now.top <= STILL_PX) {
        return { top: was.half, bottom: room.height };
    }
    return { top: 0, bottom: room.height };
}

/** Whether nothing of the screen is in both. */
export function apart(one: Band, other: Band): boolean {
    return one.bottom <= other.top || other.bottom <= one.top;
}

/** The picture `key`, `step` from `from`: the one on the `film` already, else a new one, past those of other places that lie in its way. */
export function sheetFor(film: readonly Sheet[], from: Sheet, key: string, step: Point, room: Room): Sheet {
    const there = film.find((sheet) => sheet.key === key);
    if (there !== undefined) {
        return there;
    }
    const near = step.x === 0 && Math.abs(step.y) < room.height;
    const run = near ? from.run : Math.max(...film.map((sheet) => sheet.run)) + 1;
    const past = { x: Math.sign(step.x) * room.width, y: Math.sign(step.y) * room.height };
    let at = { x: from.at.x + step.x, y: from.at.y + step.y };
    const inTheWay = (): Sheet | undefined => film.find((sheet) => sheet.run !== run
        && Math.abs(sheet.at.x - at.x) < room.width - STILL_PX && Math.abs(sheet.at.y - at.y) < room.height - STILL_PX);
    for (let other = inTheWay(); other !== undefined; other = inTheWay()) {
        at = { x: past.x === 0 ? at.x : other.at.x + past.x, y: past.y === 0 ? at.y : other.at.y + past.y };
    }
    return { key, at, run };
}

/** Whether the film passes a picture on its way from `from` to `to`: one that is off it is not needed any more. */
export function passes(sheet: Sheet, from: Point, to: Point, room: Room): boolean {
    const meets = (at: number, one: number, other: number, size: number): boolean => at < Math.max(one, other) + size && at + size > Math.min(one, other);
    return meets(sheet.at.x, from.x, to.x, room.width) && meets(sheet.at.y, from.y, to.y, room.height);
}

/** Where the film is, `share` of the way. */
export function between(from: Point, to: Point, share: number): Point {
    return { x: from.x + (to.x - from.x) * share, y: from.y + (to.y - from.y) * share };
}
