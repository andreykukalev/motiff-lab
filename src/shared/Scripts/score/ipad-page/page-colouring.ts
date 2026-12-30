// The stylus' «Закраска» on the iPad's score page (behavior.md, 4.11.9; #1303; finding 31): the app says where the stylus goes
// and the colour it lays, "none" to take the colour off (page-lead.ts), and whole bars are shaded by the same place rule as
// Select with no selection, so every press is a new passage: led over the notes it shades the bars it goes over, tapped the one
// bar under it, on a note head or beside it. What it shades goes to Swift as `coloured`, which keeps it as music-core's
// highlights; the selection never changes. A finger colours nothing.
import { barlines } from "../selection-handles.js";
import { PlaceLayer } from "../selection-place-layer.js";
import type { LeadStep, PagePoint, TickRange } from "../page-contract.js";
import { post, state } from "./page-state.js";
import { noteIdOf, selection } from "./page-selection.js";
import { scoreView } from "./page-sheet.js";
import { highlightBand, highlightRuns } from "./page-marks.js";

/** The filled bars' place layer, made by `installColouring`. */
let colouring: PlaceLayer;
/** The colour of the movement led now; null for none, and then the layer hears nothing. */
let ink: string | null = null;

/** Adds the filled bars' place layer to the page, after the selection's. */
export function installColouring(): void {
    colouring = new PlaceLayer(document.body, {
        geometry: () => state.geometry,
        beats: selection.beats,
        on: () => ink !== null,
        rule: (pointerType) => (pointerType === "touch" ? "now" : "none"),
        selection: () => null,
        show: (range) => showColouring(range),
        chosen: (range) => coloured(range),
        picked: (id) => colourBarOf(id),
        cleared: () => {},
        zoom: () => {},
        view: () => scoreView(),
        grid: (geometry) => barlines(geometry.bars),
        edges: false,
    });
}

/** A step of the stylus as it fills bars in `colour`, at a point of the window. */
export function fillBars(step: LeadStep, at: PagePoint, colour: string): boolean {
    if (step === "down") {
        ink = colour;
    }
    const has = colouring.lead(step, { clientX: at.x, clientY: at.y });
    if (step === "up" || step === "cancel") {
        ink = null;
    }
    return has;
}

/** Bars shaded: to Swift, and the next press reads no passage as there (the layer has no selection). */
function coloured(range: TickRange): void {
    colouring.settle();
    post({ coloured: { start: range.start, end: range.end } });
}

/** A note head tapped: the bar the note begins in. */
function colourBarOf(id: string): void {
    const spans = state.timeline?.spans ?? [];
    const note = spans.find((span) => span.id === noteIdOf(id)) ?? spans.find((span) => span.id === id);
    const bar = note === undefined ? undefined : state.geometry?.barAt(note.onset);
    if (bar !== undefined && Number.isFinite(bar.end)) {
        coloured({ start: bar.tick, end: bar.end });
    }
}

/** What a gesture would shade, in the colour chosen, while it is drawn; null for nothing. */
function showColouring(range: TickRange | null): void {
    for (const old of document.querySelectorAll("body > .hl-preview")) {
        old.remove();
    }
    if (range === null || state.geometry === null) {
        return;
    }
    for (const run of highlightRuns(state.geometry, range.start, range.end)) {
        highlightBand(run, `hl hl-preview ink-${ink}`);
    }
}
