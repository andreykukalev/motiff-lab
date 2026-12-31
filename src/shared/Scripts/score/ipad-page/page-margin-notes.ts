// The musician's notes in words on the iPad's score page (canvas B-67; behavior.md, 4.11.5): each by a sign with its number on the
// paper left of the system its first bar is on and of its brace, over none of the notes, those of one system one under another; and round the
// bars of the one that is open beside the notes a dashed frame. A touch of a sign tells Swift (page-taps.ts); the look is score.css's
// `.marker` and `.note-frame`. Drawn over the pages, engraving nothing.
import { token } from "../../layout/tokens.js";
import type { Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { PageNote } from "../page-sign-marks.js";
import { boxesOf } from "./page-phrase-places.js";
import { placeRuns } from "./page-runs.js";

const FRAME_CLASS = "note-frame";

/** Draws the signs, and the frame of the open note, where their bars are on the pages now, in place of those drawn before. */
export function placeMarginNotes(geometry: ScoreGeometry, notes: readonly PageNote[]): void {
    for (const old of document.querySelectorAll("body > .marker")) {
        old.remove();
    }
    const measure = (name: string): number => Number.parseFloat(token(`polka-${name}`)) || 0;
    const size = measure("measure-margin-sign");
    const gap = measure("space-xs");
    const pitch = Math.max(size + gap, measure("size-touch-min"));
    const braces = notes.length > 0 ? boxesOf(document.querySelectorAll("#pages g.grpSym")) : [];
    const onSystem = new Map<number, number>();
    for (const note of notes) {
        const bar = geometry.barAt(note.tick);
        if (bar === undefined) {
            continue;
        }
        const before = onSystem.get(bar.system) ?? 0;
        onSystem.set(bar.system, before + 1);
        const sign = signOf(note);
        sign.style.left = `${Math.max(0, leftOf(geometry.systems[bar.system], braces, size) - gap - size)}px`;
        sign.style.top = `${(bar.staves[0]?.top ?? bar.top) + before * pitch}px`;
        document.body.append(sign);
    }
    const open = notes.filter((note) => note.open === true).map((note) => ({ start: note.tick, end: note.end }));
    placeRuns(FRAME_CLASS, open, undefined, (frame, run) => {
        frame.style.top = `${run.top}px`;
        frame.style.height = `${run.bottom - run.top}px`;
    });
}

/** Where a system begins with its brace, which ends at its first staves, within `reach` of them. */
function leftOf(system: Rect, braces: readonly Rect[], reach: number): number {
    const own = braces.filter((brace) => brace.top < system.bottom && brace.bottom > system.top && Math.abs(brace.right - system.left) < reach);
    return Math.min(system.left, ...own.map((brace) => brace.left));
}

function signOf(note: PageNote): HTMLElement {
    const sign = document.createElement("button");
    sign.type = "button";
    sign.className = note.open === true ? "marker open" : "marker";
    sign.dataset.note = note.id;
    sign.textContent = String(note.number);
    sign.setAttribute("aria-label", note.label);
    return sign;
}
