// Piano fingering on the iPad's score page (version 1.10, ADR 0039; the fingering spec, items 1–4): the digits are the
// notation's own, engraved by Verovio from music-core's MEI (`<fing>`, its id "fing-" and the note's id): the player's
// graphite, a suggestion shown plum (`type="suggested"`, which Verovio adds to the class; Web/score.css). What the page
// adds: a tap on a digit names its note to Swift (page-taps.ts posts `finger`), and so does a tap on a notehead while
// Swift asks for it (a suggestion open or the Pen on: `notes`), for the 1–5 pad; and the digits of the notes where the
// suggestion's ways give different fingers are marked (`DIFFER`). A guitar version's fingers (v1.10) are engraved the same
// way, plum as a suggestion's, and take no tap.
import type { PageCommands } from "../page-contract.js";
import { pieceNoteId } from "./page-guitar.js";
import { noteIdOf } from "./page-selection.js";

/** The id of a digit Verovio engraved: "fing-" and the note's id (music-core's notation). */
const FING = "fing-";
/** The class of a digit whose note the suggestion's ways finger differently (Web/score.css). */
export const DIFFER = "fing-differ";

/** Whether a tap on a notehead names its note to Swift, for the pad (`fingering`). */
let notesTake = false;

/**
 * The digit a tap landed on: the note it fingers and the engraved digit; null elsewhere, and on a guitar version, whose
 * left-hand fingers (v1.10, «Пальцы») are the app's with no pad: a tap there is a tap on the music (E-fingering-16).
 */
export function fingerAt(target: Element | null): { id: string; element: Element } | null {
    if (target?.closest("body[data-guitar]")) {
        return null;
    }
    const element = target?.closest(`g.fing[id^="${FING}"]`) ?? null;
    return element === null ? null : { id: element.id.slice(FING.length), element };
}

/** The digit engraved now for the note `id`; null when there is none (another page, or none yet). */
export function fingerElement(id: string): Element | null {
    return document.getElementById(FING + id);
}

/**
 * The notehead a tap landed on while Swift asks for notes (a suggestion open, the Pen on): the piece's note as the
 * selection names it (`noteIdOf`: a tied note's later piece stands for the note, a draft's "draft-3" is itself), and its
 * engraved element; null elsewhere, on a tablature, or while it does not ask.
 */
export function fingerNoteAt(target: Element | null): { id: string; element: Element } | null {
    const element = notesTake ? target?.closest("g.note") ?? null : null;
    const id = element === null || pieceNoteId(element.id) !== element.id ? null : noteIdOf(element.id);
    return element === null || id === null ? null : { id, element };
}

/** What Swift tells the page after each render and as it changes: whether a notehead takes a tap, and where the ways differ. */
export function fingering({ notes, differ }: Parameters<PageCommands["fingering"]>[0]): void {
    notesTake = notes === true;
    markDiffer(document, differ ?? []);
}

/** The digits of the notes `differ` get `DIFFER`; every other digit loses it. */
export function markDiffer(root: ParentNode, differ: readonly string[]): void {
    const ids = new Set(differ);
    for (const digit of root.querySelectorAll("#pages g.fing")) {
        digit.classList.toggle(DIFFER, ids.has(digit.id.slice(FING.length)));
    }
}
