// Piano fingering on the iPad's score page (ADR 0039 with its note of 22 Dec 2026; 2.0 stage 3, canvas B-92, B-93, O-01):
// the digits are a layer over the notes (page-head-marks.ts), never engraved: the musician's own in their hand, a
// suggestion's printed in the app's colour, only at the notes Swift names (FingeringModel, the one owner of both). What the
// page adds: a tap names its note to Swift while Swift asks for it, for the 1–5 row: on or beside a notehead with the fingers'
// tool on (`notes`), on or beside a digit with the fingers' panel open (`digits`); the note waiting for its digit is ringed (`picked`).
// A guitar version's left-hand fingers (v1.10) are still the notation's own, engraved by Verovio, and take no tap.
import type { PageCommands } from "../page-contract.js";
import { nearestHead } from "../head-marks.js";
import type { Rect } from "../page-reader.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { pieceNoteId } from "./page-guitar.js";
import { noteIdOf } from "./page-selection.js";
import { isClosed } from "./page-closed-state.js";
import { digitBoxes, showHeadMarks, showHeadPick } from "./page-head-marks.js";

/** Whether a tap on a notehead names its note to Swift, for the 1–5 row (`fingering`). */
let notesTake = false;

/** The notes whose digit names its note to Swift when it is tapped, for the same row. */
let digitsTake: readonly string[] = [];

/**
 * The note a tap at (`x`, `y`), in the document's pixels, means while Swift asks for one: the notehead or, where only the
 * digits are asked for, the digit within half a touch target (`--h-touch`: either is smaller than a fingertip), as the
 * piece's note the selection names (`noteIdOf`: a tied note's later piece stands for the note) with its engraved element;
 * null elsewhere, on a tablature's note, on a closed note, or while Swift does not ask.
 */
export function fingerNoteAt(x: number, y: number): { id: string; element: Element } | null {
    const geometry = notesTake || digitsTake.length > 0 ? state.geometry : null;
    if (geometry === null) {
        return null;
    }
    const heads = geometry.notes.filter((note) => pieceNoteId(note.id) === note.id && !isClosed(note.id));
    const reach = parseFloat(token("h-touch")) / 2;
    const engraved = notesTake ? nearestHead(x, y, heads, reach) : digitAt(x, y, heads, reach);
    const element = engraved === null ? null : document.getElementById(engraved);
    const id = engraved === null ? null : noteIdOf(engraved);
    return element === null || id === null ? null : { id, element };
}

/** The note of the digit a tap means, of those that take one; null where a notehead is nearer: that tap is the music's. */
function digitAt(x: number, y: number, heads: readonly (Rect & { id: string })[], reach: number): string | null {
    const digits = digitBoxes(digitsTake);
    const nearest = nearestHead(x, y, [...digits.map((box, index) => ({ ...box, id: `digit ${index}` })), ...heads], reach);
    return digits.find((_, index) => nearest === `digit ${index}`)?.id ?? null;
}

/**
 * What Swift tells the page after each render and as it changes: whether a notehead takes a tap, or the notes whose
 * `digits` do, the musician's `own` digits and the `suggested` ones to draw, and the note `picked` for a digit.
 */
export function fingering({ notes, digits, own, suggested, picked }: Parameters<PageCommands["fingering"]>[0]): void {
    notesTake = notes === true;
    digitsTake = digits ?? [];
    showHeadMarks("fingers", [
        ...(own ?? []).map((finger) => ({ ...finger, kind: "own" as const })),
        ...(suggested ?? []).map((finger) => ({ ...finger, kind: "suggested" as const })),
    ]);
    showHeadPick(picked ?? null);
}
