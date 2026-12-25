// What of the piece's PDF was not read, in its place among the notes (kit rules, «PDF: все состояния», «Ноты из PDF»;
// canvas PD-18): the lines as the PDF's picture, that they do not sound, and a button to the PDF. The engraved systems
// after it stand lower by its height (../unread-room.ts), moved as they are, and its page is as much longer. It lies in
// its page, so it goes with it wherever the page does.
import type { PageGeometry } from "../page-reader.js";
import type { PageUnread } from "../page-tool-marks.js";
import { type Room, roomPlace, type RoomPlace, shifts, withRooms } from "../unread-room.js";
import { token } from "../../layout/tokens.js";
import { post, state } from "./page-state.js";

const UNREAD_CLASS = "unread";
/** How many pieces of a page's picture stand side by side, each going on where the one before ends. */
const LINES = 2;

/** What Swift sent last, each with its element. */
let shown: { place: PageUnread; element: HTMLElement }[] = [];

/**
 * The places not read. True when they are others than before: the pages take them at their next layout. A picture that comes
 * later fills the room its block has held for it, so it moves nothing.
 */
export function setUnread(places: readonly PageUnread[]): boolean {
    const changed = apart(places) !== apart(shown.map(({ place }) => place));
    if (changed) {
        shown.forEach(({ element }) => element.remove());
        shown = places.map((place) => ({ place, element: block(place) }));
    }
    shown.forEach(({ element }, index) => {
        const { picture } = places[index];
        if (picture !== undefined) {
            element.querySelectorAll("img").forEach((image) => {
                image.src = picture;
            });
        }
    });
    return changed;
}

/** What tells the places apart: all of them but their pictures, in one order, as Swift's come in any. */
function apart(places: readonly PageUnread[]): string {
    return JSON.stringify(places.map(({ page, tick, after, title, text, open }) => [page, tick, after, title, text, open]));
}

function made(name: string, className: string, text = ""): HTMLElement {
    const element = document.createElement(name);
    element.className = className;
    element.textContent = text;
    return element;
}

function block({ page, title, text, open }: PageUnread): HTMLElement {
    const element = made("div", UNREAD_CLASS);
    // Only of a PDF that can be opened does a picture come.
    if (open !== undefined) {
        const lines = made("div", "unread-lines");
        for (let line = 0; line < LINES; line += 1) {
            const piece = made("div", "unread-line");
            const image = document.createElement("img");
            image.alt = "";
            image.dataset.line = String(line);
            piece.append(image);
            lines.append(piece);
        }
        element.append(lines);
    }
    const words = made("div", "unread-words");
    words.append(made("strong", "", title), made("p", "", text));
    if (open !== undefined) {
        const button = made("button", "", open);
        button.dataset.page = String(page);
        words.append(button);
    }
    element.append(words);
    return element;
}

/** The pages as they stand with the places not read among their systems. Moves the engraved systems and lays the places. */
export function openRooms(engraved: readonly PageGeometry[]): PageGeometry[] {
    const pages = [...engraved];
    const places = new Map<number, { before: number; element: HTMLElement }[]>();
    for (const { place, element } of shown) {
        const at: RoomPlace | null = roomPlace(engraved, (id) => state.timeline?.measureOnset(id), place.tick, place.after);
        if (at === null) {
            element.remove();
        } else {
            places.set(at.page, [...places.get(at.page) ?? [], { before: at.before, element }]);
        }
    }
    document.querySelectorAll<HTMLElement>("#pages > .page").forEach((host, index) => {
        const svg = host.querySelector<SVGSVGElement>(":scope > svg");
        const page = engraved[index];
        if (svg === null || page === undefined) {
            return;
        }
        const here = places.get(index) ?? [];
        if (here.length > 0) {
            pages[index] = openOn(host, svg, page, here);
        } else if (host.dataset.unread !== undefined) {
            stand(host, svg, page, page.systems.map(() => 0), page.height);
            delete host.dataset.unread;
        }
    });
    return pages;
}

/** One page with its places, each between what is drawn of its neighbours. */
function openOn(host: HTMLElement, svg: SVGSVGElement, page: PageGeometry, places: readonly { before: number; element: HTMLElement }[]): PageGeometry {
    host.dataset.unread = "";
    // Measured as engraved: an opening before may have been for another width.
    stand(host, svg, page, page.systems.map(() => 0), page.height);
    const box = svg.getBoundingClientRect();
    const scale = box.width / page.width;
    const drawn = systemsOf(svg).map((system) => system.getBoundingClientRect());
    const gap = Number.parseFloat(token("polka-space-lg")) || 0;
    const rooms: Room[] = [];
    // As wide as the page's lines, though the last one may be short.
    const left = Math.min(...page.systems.map((system) => system.left));
    const right = Math.max(...page.systems.map((system) => system.right));
    let lower = 0;
    for (const { before, element } of places) {
        element.style.left = `${left * scale}px`;
        element.style.width = `${(right - left) * scale}px`;
        host.append(element);
        const top = (before > 0 ? drawn[before - 1].bottom + gap : drawn[0].top) - box.top + lower;
        element.style.top = `${top}px`;
        const height = element.offsetHeight + gap * 2;
        rooms.push({ before, height: height / scale });
        lower += height;
    }
    // The foot of the last system, or of a place after it; the page grows only by what it has no room for.
    const after = rooms.reduce((sum, room) => (room.before === page.systems.length ? sum + room.height * scale : sum), 0);
    const foot = drawn[drawn.length - 1].bottom - box.top + lower + (after > 0 ? 0 : gap);
    const height = Math.max(page.height, foot / scale);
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

/** A tap on the button of a place not read names its page of the PDF to Swift; false for a tap on anything else. */
export function tapOnUnread(target: Element | null): boolean {
    const button = target?.closest<HTMLElement>(`.${UNREAD_CLASS} button`) ?? null;
    if (button === null) {
        return false;
    }
    post({ unreadPage: Number(button.dataset.page) });
    return true;
}
