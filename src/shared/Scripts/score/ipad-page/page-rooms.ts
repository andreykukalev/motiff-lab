// The engraved systems moved apart, whole and on their own lines, never engraved again: for the pages of a PDF not read
// (page-unread.ts) and for the musician's signs over them (page-sign-room.ts). A page grows only by what it has no room for.
import type { PageGeometry } from "../page-reader.js";
import { type Room, shifts, withRooms } from "../unread-room.js";
import { token } from "../../layout/tokens.js";
import { type UnreadHere, layUnread, unreadOn } from "./page-unread.js";
import { signRoomsOn } from "./page-sign-room.js";

/** The pages as they stand with their rooms open. Moves the engraved systems and lays the places not read among them. */
export function openRooms(engraved: readonly PageGeometry[]): PageGeometry[] {
    const unread = unreadOn(engraved);
    const rooms = signRoomsOn(engraved);
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")];
    // Read of every page before any is moved, so that the document is laid out once.
    const widths = pages.map((host) => host.getBoundingClientRect().width);
    return engraved.map((page, index) => {
        const host = pages[index];
        const svg = host?.querySelector<SVGSVGElement>(":scope > svg") ?? null;
        if (svg === null) {
            return page;
        }
        const [places, signs] = [unread.get(index) ?? [], rooms[index]];
        if (places.length > 0 || signs.some((room) => room > 0)) {
            return openOn(host, svg, page, widths[index] / page.width, places, signs);
        }
        if (host.dataset.rooms !== undefined) {
            stand(host, svg, page, page.systems.map(() => 0), page.height);
            delete host.dataset.rooms;
        }
        return page;
    });
}

/** One page with the places not read on it and with `signs`, the room of each of its systems for the signs over it, in pixels. */
function openOn(host: HTMLElement, svg: SVGSVGElement, page: PageGeometry, scale: number, places: readonly UnreadHere[], signs: readonly number[]): PageGeometry {
    host.dataset.rooms = "";
    const gap = Number.parseFloat(token("polka-space-lg")) || 0;
    const rooms: Room[] = signs.flatMap((room, before) => (room > 0 ? [{ before, height: room / scale }] : []));
    let foot = Math.max(0, ...page.bars.map((bar) => bar.ink.bottom)) + gap / scale;
    if (places.length > 0) {
        // Measured as engraved: an opening before may have been for another width.
        stand(host, svg, page, page.systems.map(() => 0), page.height);
        const drawn = systemsOf(svg).map((system) => system.getBoundingClientRect());
        const box = svg.getBoundingClientRect();
        rooms.push(...layUnread(host, box, page, places, drawn, signs, gap));
        // The foot of the last system, or of a place after it, which has its own room under it.
        foot = (drawn[drawn.length - 1].bottom - box.top + (rooms.some((room) => room.before === page.systems.length) ? 0 : gap)) / scale;
    }
    const height = Math.max(page.height, foot + rooms.reduce((sum, room) => sum + room.height, 0));
    const shift = shifts(page, rooms);
    stand(host, svg, page, shift, height);
    return withRooms(page, shift, height);
}

/** The engraved systems with bars, as page-reader.ts has them. */
function systemsOf(svg: SVGSVGElement): SVGGElement[] {
    return [...svg.querySelectorAll<SVGGElement>("g.system")].filter((system) => system.querySelector("g.measure g.staff") !== null);
}

/** The page `height` high in its own units, each of its systems lower by its `shift`. */
function stand(host: HTMLElement, svg: SVGSVGElement, page: PageGeometry, shift: readonly number[], height: number): void {
    const inner = svg.querySelector<SVGSVGElement>("svg.definition-scale");
    // The systems are drawn in the units of the page's inner picture, finer than the page's.
    const finer = inner === null ? 1 : inner.viewBox.baseVal.width / page.width;
    for (const picture of inner === null ? [svg] : [svg, inner]) {
        const view = picture.viewBox.baseVal;
        picture.setAttribute("viewBox", `${view.x} ${view.y} ${view.width} ${height * (picture === inner ? finer : 1)}`);
    }
    host.style.setProperty("--page-ratio", `${page.width} / ${height}`);
    systemsOf(svg).forEach((system, index) => {
        system.setAttribute("transform", `translate(0 ${(shift[index] ?? 0) * finer})`);
    });
}
