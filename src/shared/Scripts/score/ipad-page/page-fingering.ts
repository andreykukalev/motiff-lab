// Piano fingering on the iPad's score page (ADR 0039 with its note of 22 Dec 2026; canvas IN-29, IN-30, B-93): the digits are a
// layer over the notes (page-head-marks.ts), never engraved: the musician's own in their hand, a suggestion's printed as an
// edition prints them, only at the notes Swift names (FingeringModel, the one owner of both). What the page adds: a tap on or
// beside a notehead, or on its digit, names its note to Swift while Swift asks for it (`notes`: the fingers' tool on, or «Пальцы»
// open), for the 1–5 row, and the note waiting for its digit is ringed (`picked`).
// A guitar version's left-hand fingers (v1.10) are still the notation's own, engraved by Verovio, and take no tap.
import type { PageCommands } from "../page-contract.js";
import { nearestHead } from "../head-marks.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { pieceNoteId } from "./page-guitar.js";
import { noteIdOf } from "./page-selection.js";
import { isClosed } from "./page-closed-state.js";
import { digitBoxes, showHeadMarks, showHeadPick } from "./page-head-marks.js";

/** Whether a tap names the piece's note `id` to Swift, for the 1–5 row (`fingering`). */
let takes: (id: string) => boolean = () => false;

/**
 * The notehead a tap at (`x`, `y`), in the document's pixels, means while Swift asks for notes: the one it, or its digit, is within
 * `reach` of, half a touch target when not given (`--h-touch`: a notehead is smaller than a fingertip), as the piece's note the
 * selection names (`noteIdOf`: a tied note's later piece stands for the note) with its engraved element; null elsewhere, on a
 * tablature's note, on a closed note, or on one Swift does not ask for.
 */
export function fingerNoteAt(x: number, y: number, reach = parseFloat(token("h-touch")) / 2): { id: string; element: Element } | null {
    const asked = (engraved: string): boolean => {
        const id = noteIdOf(engraved);
        return id !== null && takes(id);
    };
    const heads = (state.geometry?.notes ?? []).filter((note) => pieceNoteId(note.id) === note.id && asked(note.id) && !isClosed(note.id));
    const engraved = heads.length === 0 ? null : nearestHead(x, y, [...heads, ...digitBoxes().filter((digit) => asked(digit.id))], reach);
    const element = engraved === null ? null : document.getElementById(engraved);
    const id = engraved === null ? null : noteIdOf(engraved);
    return element === null || id === null ? null : { id, element };
}

/**
 * What Swift tells the page after each render and as it changes: which notes take a tap (`notes`: all of them, or those named),
 * the musician's `own` digits and the `suggested` ones to draw, and the note `picked` for a digit.
 */
export function fingering({ notes, own, suggested, picked }: Parameters<PageCommands["fingering"]>[0]): void {
    const named = notes === "all" ? null : new Set(notes);
    takes = (id) => named?.has(id) ?? true;
    showHeadMarks("fingers", [
        ...(own ?? []).map((finger) => ({ ...finger, kind: "own" as const })),
        ...(suggested ?? []).map((finger) => ({ ...finger, kind: "suggested" as const })),
    ]);
    showHeadPick(picked ?? null);
}
