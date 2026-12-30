// Room held under the notes, so that they scroll further than they reach, for a view that keeps its first system in a taller
// room (`holdView`, page-top.ts), until a page is turned or the notes are laid out anew.
import { placeWithin, viewReach } from "./page-turning.js";

/** The room under the notes a scroll needs: a mark at its end, which the document reaches to; null while there is none. */
let room: HTMLElement | null = null;
/** Where that room ends; 0 for none. */
let end = 0;

/** Whether the view has room under it, so it scrolls up and down though it is no taller than the room. */
export function footHeld(): boolean {
    return room !== null;
}

/** The room under the notes goes: «По страницам» the view stands whole again, «Лентой» the notes stay where they are. */
export function releaseFoot(): void {
    if (room === null) {
        return;
    }
    holdRoom(0);
    placeWithin(window.scrollY);
}

/** Room under the notes for a view that starts at `top` (page-top.ts), where they end before its foot; else none for it. */
export function holdView(top: number): void {
    holdRoom(0);
    const foot = top + window.innerHeight;
    if (foot > viewReach()) {
        holdRoom(foot);
    }
}

/** How far down the room held under the notes reaches; 0 for none. */
export function heldReach(): number {
    return end;
}

/** How far down the notes reach, without the room held under them and the signs laid over them, which may still be where the notes were before. */
export function ownReach(): number {
    return Math.max(document.documentElement.clientHeight, Math.round(document.body.getBoundingClientRect().bottom + window.scrollY));
}

/** The document reaches down to `to`, by a mark laid there that shows nothing; for 0, no mark. */
function holdRoom(to: number): void {
    end = to;
    if (to === 0) {
        room?.remove();
        room = null;
        return;
    }
    if (room === null) {
        room = document.createElement("div");
        room.className = "foot-room";
        room.setAttribute("aria-hidden", "true");
        document.body.append(room);
    }
    room.style.top = `${to - 1}px`;
}
