// Room held under the notes, so that they scroll further than they reach: for the open strip, and for a view that keeps its
// first system in a taller room (`holdView`, page-top.ts), until a page is turned or the notes are laid out anew.
//
// The open whole-piece strip over the notes' foot (Swift's `stripFoot`: how far it rises over them, 0 once it is thin),
// which never covers the line with the cursor (Andrei's answer 5 of 23.12; canvas F-11; the rule: ../strip-foot.ts). The
// notes really scroll, up by a system, with room under them where the document has none, so a finger can bring them back;
// a turn of the pages, a view turned to and the strip closed take the room away first, so pages turn as with no strip.
// Looked at as the strip opens, as the standing cursor comes to another line and as a view is turned to; never while the
// piece plays or the cursor is held, and never against a scroll by hand.
import type { PageCommands } from "../page-contract.js";
import { clearOfFoot } from "../strip-foot.js";
import { state } from "./page-state.js";
import { aheadShown } from "./page-ahead.js";
import { cursorPlace, cursorHeld } from "./page-playheads.js";
import { heard } from "./page-sounding.js";
import { lineBox } from "./page-whole-line.js";
import { besideView, placeWithin, turningPages, viewReach, zoomed } from "./page-turning.js";

/** How much of the view's foot the open strip covers, in pixels. */
let covered = 0;
/** The room under the notes a scroll needs: a mark at its end, which the document reaches to; null while there is none. */
let room: HTMLElement | null = null;
/** Where that room ends, for the open strip and for a view that keeps its first system (`holdView`); 0 for none. */
const ends = { strip: 0, view: 0 };
/** The cursor came to another line and it was not looked at yet. */
let moved = false;

/** The strip rose over the notes or went back (`height`). True when the notes scrolled out from under it. */
export function stripFoot({ height }: Parameters<PageCommands["stripFoot"]>[0]): boolean {
    covered = Math.max(0, height);
    if (covered === 0) {
        if (ends.strip > 0) {
            ends.strip = 0;
            holdRoom();
            placeWithin(window.scrollY);
        }
        return false;
    }
    return clearFoot();
}

/** Whether the view has room under it, so it scrolls up and down though it is no taller than the room. */
export function footHeld(): boolean {
    return room !== null;
}

/** Scrolls the notes so that the strip does not cover the line with the cursor; false where it does not. */
export function clearFoot(): boolean {
    const geometry = state.geometry;
    const cursor = cursorPlace();
    if (covered === 0 || geometry === null || cursor === null || state.focus || heard.playing || cursorHeld() || aheadShown() || zoomed()) {
        return false;
    }
    moved = false;
    if (besideView([{ x: cursor.x, page: cursor.page, top: cursor.top }])) {
        return false;
    }
    const systems = geometry.systems.map((_, index) => index).filter((index) => geometry.systems[index].page === cursor.page);
    const at = systems.indexOf(geometry.barAt(cursor.bar)?.system ?? -1);
    const to = clearOfFoot(systems.map((system) => lineBox(geometry, system)), at, { top: window.scrollY, height: window.innerHeight, covered });
    if (to === null) {
        return false;
    }
    ends.strip = to + window.innerHeight;
    holdRoom();
    if (turningPages()) {
        placeWithin(to);
    } else {
        window.scrollTo({ top: to, behavior: "smooth" });
    }
    return true;
}

/** The cursor was drawn, on `another` line than before or on the same: the line is looked at once it stands. */
export function cursorDrawn(another: boolean): void {
    moved ||= another;
    if (moved && covered > 0) {
        clearFoot();
    }
}

/** The room under the notes goes: «По страницам» the view stands whole again, «Лентой» the notes stay where they are. */
export function releaseFoot(): void {
    if (room === null) {
        return;
    }
    ends.strip = 0;
    ends.view = 0;
    holdRoom();
    placeWithin(window.scrollY);
}

/** Room under the notes for a view that starts at `top` (page-top.ts), where they end before its foot; else none for it. */
export function holdView(top: number): void {
    ends.view = 0;
    holdRoom();
    const end = top + window.innerHeight;
    if (end > viewReach()) {
        ends.view = end;
        holdRoom();
    }
}

/** How far down the room held under the notes reaches; 0 for none. */
export function heldReach(): number {
    return Math.max(ends.strip, ends.view);
}

/** How far down the document reaches by itself, without the room held under the notes. */
export function ownReach(): number {
    const page = document.documentElement;
    return room === null ? page.scrollHeight : Math.max(page.clientHeight, Math.round(document.body.getBoundingClientRect().bottom + window.scrollY));
}

/** The document reaches down to where the room held ends, by a mark laid there that shows nothing; with none held, no mark. */
function holdRoom(): void {
    const end = heldReach();
    if (end === 0) {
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
    room.style.top = `${end - 1}px`;
}
