// Piano fingering on the iPad's score page (ADR 0039 with its note of 22 Dec 2026; 2.0 stage 3, canvas B-92, B-93, O-01):
// the digits are a layer over the notes (page-head-marks.ts), never engraved: the musician's own in their hand, a
// suggestion's printed in the app's frame, only at the notes Swift names (FingeringModel, the one owner of both). What the
// page adds: a tap on or beside a notehead names its note to Swift while Swift asks for it (the fingers' tool on, or a
// finger being pinned in a suggestion: `notes`), for the 1–5 row, and the note waiting for its digit is ringed (`picked`).
// A guitar version's left-hand fingers (v1.10) are still the notation's own, engraved by Verovio, and take no tap.
import type { PageCommands } from "../page-contract.js";
import { nearestHead } from "../head-marks.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { pieceNoteId } from "./page-guitar.js";
import { noteIdOf } from "./page-selection.js";
import { isClosed } from "./page-closed-state.js";
import { showHeadMarks, showHeadPick } from "./page-head-marks.js";

/** Whether a tap on a notehead names its note to Swift, for the 1–5 row (`fingering`). */
let notesTake = false;

/**
 * The notehead a tap at (`x`, `y`), in the document's pixels, means while Swift asks for notes: the one within half a
 * touch target (`--h-touch`: a notehead is smaller than a fingertip), as the piece's note the selection names
 * (`noteIdOf`: a tied note's later piece stands for the note) with its engraved element; null elsewhere, on a
 * tablature's note, on a closed note, or while Swift does not ask.
 */
export function fingerNoteAt(x: number, y: number): { id: string; element: Element } | null {
    const geometry = notesTake ? state.geometry : null;
    if (geometry === null) {
        return null;
    }
    const heads = geometry.notes.filter((note) => pieceNoteId(note.id) === note.id && !isClosed(note.id));
    const engraved = nearestHead(x, y, heads, parseFloat(token("h-touch")) / 2);
    const element = engraved === null ? null : document.getElementById(engraved);
    const id = engraved === null ? null : noteIdOf(engraved);
    return element === null || id === null ? null : { id, element };
}

/**
 * What Swift tells the page after each render and as it changes: whether a notehead takes a tap, the musician's `own`
 * digits and the `suggested` ones to draw (those of `differ`, where the suggestion's ways give different fingers, with a
 * broken frame), and the note `picked` for a digit.
 */
export function fingering({ notes, own, suggested, differ, picked }: Parameters<PageCommands["fingering"]>[0]): void {
    notesTake = notes === true;
    const differing = new Set(differ ?? []);
    showHeadMarks("fingers", [
        ...(own ?? []).map((finger) => ({ ...finger, kind: "own" as const })),
        ...(suggested ?? []).map((finger) => ({ ...finger, kind: "suggested" as const, differ: differing.has(finger.id) })),
    ]);
    showHeadPick(picked ?? null);
}
