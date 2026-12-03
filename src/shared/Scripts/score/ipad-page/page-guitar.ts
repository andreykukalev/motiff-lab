// The guitar view on the iPad's score page (version 1.9, и-1, ADR 0038): the pages are a guitar version's, engraved from
// music-core's `guitar.view` like any notes, so the selection, the playheads and the paging work on them as on the piano's.
// What the page adds: the chord legend under the first page's title (chord-legend.ts), the chords the engine is unsure of
// marked «?» after their names, and `data-guitar`, under which Web/score.css hides the player's marks written on the
// piano's notes (they would lie in the wrong places) and greys the chord names found from the notes. What a tap finds
// there (и-3, page-taps.ts posts it): a tablature's note, for the other places it could take, and a chord name, by its
// place among the answer's chords, for its shape. In a guitar draft (и-4) the notes the player put on another string are
// plum, as a draft's step taken (`markMoved`).
import { legendSvg } from "../chord-legend.js";
import type { PageCommands } from "../page-contract.js";

const SVG = "http://www.w3.org/2000/svg";
/** The tablature's ids (music-core's `FrettedNotation.TabIdPrefix`): a note's is "tab-" and the piece's note's id, a group's
 * struck together "tab-c_" and its first note's. */
const TAB = "tab-";
const TAB_GROUP = "tab-c_";
/** The class of a note the player put on another string in a guitar draft (Web/score.css: plum). */
export const MOVED = "guitar-moved";

/**
 * The piece's note an engraved note is: on the tablature the note it stands for, a group of the tablature none (null);
 * on the staff the note itself. The one place the tablature's ids are read: what the page posts and what it tints.
 */
export function pieceNoteId(id: string): string | null {
    if (id.startsWith(TAB_GROUP)) {
        return null;
    }
    return id.startsWith(TAB) ? id.slice(TAB.length) : id;
}

/**
 * Whether an engraved note is one of the piece's notes `ids`: the note itself, a later piece of a tied one ("…-2"), or the
 * same note on the tablature. What the page tints (`tint`) and rings (`highlight`) is found so.
 */
export function standsFor(id: string, ids: ReadonlySet<string>): boolean {
    const note = pieceNoteId(id);
    return note !== null && (ids.has(note) || ids.has(note.replace(/-\d+$/, "")));
}

/** The tablature's note a tap landed on (v1.9 и-3): the piece's note it stands for and its engraved element; null elsewhere. */
export function tabNoteAt(target: Element | null): { id: string; element: Element } | null {
    const element = target?.closest(`g.note[id^="${TAB}"]`) ?? null;
    const id = element === null ? null : pieceNoteId(element.id);
    return element !== null && id !== null ? { id, element } : null;
}

/** The chord name a tap landed on, by its place among the answer's chords (`data-chord`, see `chordNames`); null elsewhere. */
export function chordNameAt(target: Element | null): { index: number; element: Element } | null {
    const element = target?.closest("g.harm[data-chord]") ?? null;
    return element === null ? null : { index: Number(element.getAttribute("data-chord")), element };
}

/** The chord name drawn now at that place among the answer's chords; null when there is none (other pages). */
export function chordNameElement(index: number): Element | null {
    return document.querySelector(`#pages g.harm[data-chord="${index}"]`);
}

/** The guitar view on or off, its legend (none: no chords) and which of its chords, counted in order, are uncertain. */
export function guitar({ on, legend, chords, uncertain, moved }: Parameters<PageCommands["guitar"]>[0]): void {
    document.body.toggleAttribute("data-guitar", on === true);
    markMoved(document, on === true ? moved ?? [] : []);
    for (const old of document.querySelectorAll("#pages .chord-legend, #pages .harm-unsure")) {
        old.remove();
    }
    for (const named of document.querySelectorAll("#pages g.harm[data-chord]")) {
        named.removeAttribute("data-chord");
    }
    if (on !== true) {
        return;
    }
    if (legend !== null && legend !== undefined) {
        drawLegend(legend);
    }
    const names = chordNames(chords ?? 0);
    names.forEach((name, index) => name.setAttribute("data-chord", String(index)));
    markUncertain(names, uncertain ?? []);
}

/**
 * The chord names on the pages in order, each the answer's chord at its place, so a tap names it (`data-chord`) and a «?»
 * marks it; none unless the pages hold every chord the answer named (`count`), so a name never stands for another.
 */
function chordNames(count: number): Element[] {
    const names = [...document.querySelectorAll("#pages > .page > svg g.harm")];
    return names.length === count ? names : [];
}

/**
 * The notes the player put on another string in a guitar draft (v1.9 и-4), `moved` by the draft's ids: each engraved
 * note that stands for one, on the staff and on the tablature, gets `MOVED`; every other loses it.
 */
export function markMoved(root: ParentNode, moved: readonly string[]): void {
    const ids = new Set(moved);
    for (const note of root.querySelectorAll("#pages g.note")) {
        note.classList.toggle(MOVED, ids.size > 0 && standsFor(note.id, ids));
    }
}

/** The staff space of a staff: the distance between its first two lines, in its SVG's units; 0 when it has none. */
function staffSpace(staff: Element): number {
    const lines = [...staff.querySelectorAll(":scope > path")]
        .map((path) => /^M\s*[\d.-]+\s+([\d.-]+)/.exec(path.getAttribute("d") ?? "")?.[1])
        .filter((y): y is string => y !== undefined)
        .map(Number);
    return lines.length >= 2 ? Math.abs(lines[1]! - lines[0]!) : 0;
}

/** The legend between the first page's title and its first system, as wide as the system. */
function drawLegend(legend: NonNullable<Parameters<PageCommands["guitar"]>[0]["legend"]>): void {
    const page = document.querySelector("#pages > .page > svg");
    const system = page?.querySelector("g.system");
    const staff = system?.querySelector("g.staff");
    if (!page || !(system instanceof SVGGraphicsElement) || !staff || !(system.parentNode instanceof SVGElement)) {
        return;
    }
    const head = page.querySelector("g.pgHead");
    const space = staffSpace(staff);
    const systemBox = system.getBBox();
    const top = head instanceof SVGGraphicsElement ? head.getBBox().y + head.getBBox().height + (space / 2) : 0;
    const markup = legendSvg(legend, { x: systemBox.x, y: top, width: systemBox.width, height: systemBox.y - top - (space / 2), space });
    if (markup === "" || space <= 0) {
        return;
    }
    const holder = document.createElementNS(SVG, "g");
    holder.innerHTML = markup;
    const drawn = holder.firstElementChild;
    if (drawn) {
        system.parentNode.insertBefore(drawn, system);
    }
}

/** The chords the engine is unsure of, by their place among the chord names (`chordNames`): a «?» after each name. */
function markUncertain(names: Element[], uncertain: number[]): void {
    for (const index of uncertain) {
        const text = names[index]?.querySelector("text");
        if (!text) {
            continue;
        }
        const mark = document.createElementNS(SVG, "tspan");
        mark.setAttribute("class", "harm-unsure");
        mark.textContent = "?";
        text.appendChild(mark);
    }
}
