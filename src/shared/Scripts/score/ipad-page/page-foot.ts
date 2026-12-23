// The open whole-piece strip over the notes' foot (Swift's `stripFoot`: how far it rises over them, 0 once it is thin),
// which never covers the line with the cursor (Andrei's answer 5 of 23.12; canvas F-11; the rule: ../strip-foot.ts). The
// notes really scroll, up by a system, with room under them where the document has none, so a finger can bring them back;
// a turn of the pages, a view turned to and the strip closed take the room away first, so pages turn as with no strip.
// Looked at as the strip opens, as the standing cursor comes to another line and as a view is turned to; never while the
// piece plays or the cursor is held, and never against a scroll by hand.
import type { PageCommands } from "../page-contract.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { clearOfFoot, type FootLine } from "../strip-foot.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { aheadShown } from "./page-ahead.js";
import { cursorPlace, cursorHeld } from "./page-playheads.js";
import { heard } from "./page-sounding.js";
import { besideView, placeWithin, turningPages, zoomed } from "./page-turning.js";

/** How much of the view's foot the open strip covers, in pixels. */
let covered = 0;
/** The room under the notes the scroll needs: a mark at its end, which the document reaches to; null while there is none. */
let room: HTMLElement | null = null;
/** The cursor came to another line and it was not looked at yet. */
let moved = false;

/** The strip rose over the notes or went back (`height`). True when the notes scrolled out from under it. */
export function stripFoot({ height }: Parameters<PageCommands["stripFoot"]>[0]): boolean {
    covered = Math.max(0, height);
    if (covered === 0) {
        releaseFoot();
        return false;
    }
    return clearFoot();
}

/** Whether the view has room under it for the strip, so it scrolls up and down though it is no taller than the room. */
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
    const to = clearOfFoot(systems.map((system) => footLine(geometry, system)), at, { top: window.scrollY, height: window.innerHeight, covered });
    if (to === null) {
        return false;
    }
    hold(to + window.innerHeight);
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
    room.remove();
    room = null;
    placeWithin(window.scrollY);
}

/** A system with the phrases' numbers over it, and a little under its lowest ink. */
function footLine(geometry: ScoreGeometry, system: number): FootLine {
    const bars = geometry.systems[system].bars.map((index) => geometry.bars[index]);
    const above = Number.parseFloat(token("polka-measure-phrase-number-above")) || 0;
    return {
        top: Math.min(...bars.map((bar) => Math.min(bar.ink.top, (bar.staves[0]?.top ?? bar.top) - above))),
        bottom: geometry.lineInkBottom(system) + (Number.parseFloat(token("polka-space-sm")) || 0),
    };
}

/** The document reaches down to `end` at least, by a mark laid there that shows nothing. */
function hold(end: number): void {
    if (room === null) {
        room = document.createElement("div");
        room.className = "foot-room";
        room.setAttribute("aria-hidden", "true");
        document.body.append(room);
    }
    room.style.top = `${end - 1}px`;
}
