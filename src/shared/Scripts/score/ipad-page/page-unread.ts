// What of the piece's PDF was not read, in its place among the notes (kit rules, «PDF: все состояния», «Ноты из PDF»;
// canvas PD-18): the lines as the PDF's picture, that they do not sound, and a button to the PDF. The engraved systems
// after it stand lower by its height (../unread-room.ts; page-rooms.ts moves them as they are), and its page is as much longer. It lies in
// its page, so it goes with it wherever the page does.
import type { PageGeometry } from "../page-reader.js";
import type { PageUnread } from "../page-tool-marks.js";
import { type Room, roomPlace, type RoomPlace } from "../unread-room.js";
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

/** A place not read where it goes on its page: before a system, their count for after the last. */
export interface UnreadHere {
    before: number;
    element: HTMLElement;
}

/** The places not read by the index of the page each goes on; one whose bar is on no page is taken away. */
export function unreadOn(engraved: readonly PageGeometry[]): Map<number, UnreadHere[]> {
    const places = new Map<number, UnreadHere[]>();
    for (const { place, element } of shown) {
        const at: RoomPlace | null = roomPlace(engraved, (id) => state.timeline?.measureOnset(id), place.tick, place.after);
        if (at === null) {
            element.remove();
        } else {
            places.set(at.page, [...places.get(at.page) ?? [], { before: at.before, element }]);
        }
    }
    return places;
}

/**
 * Lays a page's places not read, each between what is drawn of its neighbours (`drawn`, the systems as engraved), lower by the
 * room the `signs` of the systems over it have. Answers the room each takes, `gap` over and under it.
 */
export function layUnread(host: HTMLElement, box: DOMRect, page: PageGeometry, places: readonly UnreadHere[], drawn: readonly DOMRect[], signs: readonly number[], gap: number): Room[] {
    const scale = box.width / page.width;
    // As wide as the page's lines, though the last one may be short.
    const left = Math.min(...page.systems.map((system) => system.left));
    const right = Math.max(...page.systems.map((system) => system.right));
    let lower = 0;
    return places.map(({ before, element }) => {
        element.style.left = `${left * scale}px`;
        element.style.width = `${(right - left) * scale}px`;
        host.append(element);
        const over = signs.slice(0, before).reduce((sum, room) => sum + room, 0);
        element.style.top = `${(before > 0 ? drawn[before - 1].bottom + gap : drawn[0].top) - box.top + lower + over}px`;
        const height = element.offsetHeight + gap * 2;
        lower += height;
        return { before, height: height / scale };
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
