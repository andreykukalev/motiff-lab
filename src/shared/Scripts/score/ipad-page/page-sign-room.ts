// The room the musician's signs take over the systems of the iPad's score page (../sign-room.ts): measured after each drawing of
// the signs (page-phrases.ts) and kept here, the one owner; page-rooms.ts moves the systems by it at the next layout, and
// page-layout.ts `roomForSigns` lays the page out for it. While signs are hidden (sight-reading, the eye closed, the layer
// «фразы» or «имена мест» off) no system closes up, so the notes stay where they are and the signs find their room as they come back.
import type { PageGeometry, Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { type SignOver, otherRooms, roomsFor } from "../sign-room.js";
import { token } from "../../layout/tokens.js";
import { shown } from "./page-phrase-state.js";
import { boxesOf, engravedOn, pageOf, stavesOn } from "./page-phrase-places.js";

/** How much lower than engraved each system stands, by its number in the piece, in pixels, and how much lower the signs drawn last need it. */
let standing: readonly number[] = [];
let wanted: readonly number[] = [];

/** Other pages: their systems stand as engraved until signs are drawn over them. */
export function forgetSignRooms(): void {
    standing = [];
    wanted = [];
}

/** The signs were drawn, `signs` where they stand: the room each system needs for them. `seen`: what the drawing read of the page. */
export function measureSignRooms(geometry: ScoreGeometry, signs: readonly SignOver[], seen: Map<number, Rect[]>): void {
    const read = new Map<number, Rect[]>();
    const above = (system: number): Rect[] => {
        const boxes = read.get(system) ?? hangingOver(geometry, system, seen);
        read.set(system, boxes);
        return boxes;
    };
    const rooms = roomsFor(signs, above, standing, Number.parseFloat(token("polka-space-2xs")) || 0);
    const kept = standing.some((room) => room > 0) && signsHidden();
    wanted = kept ? rooms.map((room, system) => Math.max(room, standing[system] ?? 0)) : rooms;
}

/** Whether signs drawn now do not show, so that they have no size to be measured by. */
function signsHidden(): boolean {
    const { body } = document;
    return body.hasAttribute("data-concert") || body.hasAttribute("data-notes-only") || body.classList.contains("hide-phrases") || shown.placesHidden;
}

/** Whether the signs drawn last need the systems elsewhere than they stand. */
export function signsNeedRoom(): boolean {
    return otherRooms(wanted, standing);
}

/** The room the signs need of each system of each page, taken now: page-rooms.ts moves the systems by it. */
export function signRoomsOn(pages: readonly PageGeometry[]): number[][] {
    standing = wanted;
    let first = 0;
    return pages.map(({ systems }) => {
        const rooms = systems.map((_, system) => standing[first + system] ?? 0);
        first += systems.length;
        return rooms;
    });
}

/** What a sign over `system` may not lie on: what is on the system above it and hangs under it, a place not read between the two, or, over the page's first, the title and the page's edge. */
function hangingOver(geometry: ScoreGeometry, system: number, seen: Map<number, Rect[]>): Rect[] {
    const bar = geometry.bars.find((each) => each.system === system);
    const page = bar === undefined ? undefined : pageOf(bar);
    if (bar === undefined || page === undefined) {
        return [];
    }
    const host = `#pages > .page[data-page="${bar.page}"]`;
    const over = geometry.bars.find((each) => each.system === system - 1 && each.page === bar.page);
    const places = boxesOf(document.querySelectorAll(`${host} > .unread`)).filter((place) => place.top < bar.top && (over === undefined || place.top > over.top));
    return over === undefined
        ? [{ ...page, bottom: page.top }, ...boxesOf(document.querySelectorAll(`${host} g.pgHead text`)), ...places]
        : [...engravedOn(over, seen), ...stavesOn(geometry, over.system), ...places];
}
