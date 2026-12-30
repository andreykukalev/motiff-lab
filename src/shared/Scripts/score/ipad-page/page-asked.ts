// The places a question to the assistant is about (brief 4.14.10; canvas NT-14): each filled in the notes as the chosen place is
// (Web/score.css `.asked-band`), without its edges, while the assistant's panel is open. Swift's PolkaAskedInNotes says which:
// not the chosen place, which has its own band. Hidden while sight-reading and with the eye closed.
import type { PageCommands, TickRange } from "../page-contract.js";
import { placeRuns } from "./page-runs.js";

const ASKED_CLASS = "asked-band";

let shown: TickRange[] = [];

/** The places, in the piece's ticks; none takes them away. Answers how many bands it drew. */
export function asked({ places }: Parameters<PageCommands["asked"]>[0]): number {
    shown = places ?? [];
    return placeAsked();
}

/** Draws the bands where their bars are on the pages now. */
export function placeAsked(): number {
    return placeRuns(ASKED_CLASS, shown, undefined, (mark, run) => {
        mark.style.top = `${run.top}px`;
        mark.style.height = `${run.bottom - run.top}px`;
    });
}
