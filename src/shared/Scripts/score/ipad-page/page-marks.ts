// The player's marks over the bars on the iPad's score page: the margin notes by their signs
// (page-margin-notes.ts), and highlights as translucent bands in an ink behind the staves (`notes`), cut where they start and end
// inside a bar; a tap on a marker gives the note to Swift (page-taps.ts). Each layer of marks can be hidden for a clean
// page (`layers`).
import type { Rect } from "../page-reader.js";
import type { Run, ScoreGeometry } from "../score-geometry.js";
import type { ScoreTimeline } from "../score-timeline.js";
import type { PageCommands, PageHighlight } from "../page-contract.js";
import type { PageNote } from "../page-sign-marks.js";
import { state } from "./page-state.js";
import { selection } from "./page-selection.js";
import { placeMarginNotes } from "./page-margin-notes.js";
import { placePerformance, placeTaken } from "./page-versions.js";
import { standsFor } from "./page-guitar.js";
import { hidePlaces, placePhrases } from "./page-phrases.js";

/**
 * The layers of marks that can be hidden: the pencil, notes and highlights, the analysis (rings), Check and the
 * phrases' marks (v1.2), and the player's fingering (v1.10), each by its class on the page (score.css); the places' flags and names
 * are not drawn while theirs is hidden (`hidePlaces`).
 */
const LAYERS = ["ink", "notes", "analysis", "check", "phrases", "fingering"];

let notesShown: PageNote[] = [];
let highlightsShown: PageHighlight[] = [];

/**
 * The margin notes, each { id, tick, end, number, label, open }, by their signs at the left of their first bar's system; and the highlights, each { id, start, end, ink }, as bands behind the
 * staves of their bars in "pink", "amber", "forest", "blue" or "violet" (a file of an earlier app's has "carmine" and "ochre" too).
 */
export function notes({ notes, highlights }: Parameters<PageCommands["notes"]>[0]): number {
    notesShown = notes ?? [];
    highlightsShown = highlights ?? [];
    placeNotes();
    return document.querySelectorAll("body > .marker").length + document.querySelectorAll("body > .hl").length;
}

/**
 * Gives the notes engraved in `root` with these ids, or a later piece of one tied over ("…-2"), or the same note on a
 * guitar version's tablature ("tab-" and its id, ADR 0038), the class; none lose it.
 */
export function tint(root: ParentNode, timeline: ScoreTimeline | null, ids: ReadonlySet<string>, name: string): void {
    for (const old of root.querySelectorAll(`.${name}`)) {
        old.classList.remove(name);
    }
    if (timeline === null || ids.size === 0) {
        return;
    }
    for (const span of timeline.spans) {
        if (standsFor(span.id, ids)) {
            root.querySelector(`#${CSS.escape(span.id)}`)?.classList.add(name);
        }
    }
}

/**
 * A highlight's band: the staves of the bars it lies in, cut where it starts and ends inside a bar, as the selection's band
 * is (ScoreBeats.cutEdges), since an earlier app shaded beats and sixteenths too (finding 31).
 */
export function highlightRuns(geometry: ScoreGeometry, start: number, end: number): Run[] {
    const runs = geometry.band(start, end, 2);
    selection.beats.cutEdges(geometry, runs, start, end);
    return runs;
}

/** A band of a highlight over the page, in the classes given. */
export function highlightBand(run: Rect, className: string): HTMLElement {
    const band = document.createElement("div");
    band.className = className;
    band.setAttribute("aria-hidden", "true");
    band.style.left = `${run.left}px`;
    band.style.top = `${run.top}px`;
    band.style.width = `${run.right - run.left}px`;
    band.style.height = `${run.bottom - run.top}px`;
    document.body.append(band);
    return band;
}

/** Draws the marks over the bars again where the bars are now: a version's taken bars, highlights, notes, labels. */
export function placeNotes(): void {
    for (const old of document.querySelectorAll("body > .hl, body > .perf-marker, body > .taken-bar")) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    placeTaken(geometry);
    for (const highlight of highlightsShown) {
        for (const run of highlightRuns(geometry, highlight.start, highlight.end)) {
            highlightBand(run, `hl ink-${highlight.ink}`).dataset.highlight = highlight.id;
        }
    }
    placeMarginNotes(geometry, notesShown);
    placePerformance(geometry);
}

/**
 * Hides the layers named, for a clean page; the others show. Returns what is hidden.
 */
export function layers({ hidden }: Parameters<PageCommands["layers"]>[0]): string[] {
    const names = hidden ?? [];
    const places = hidePlaces(names.includes("places"));
    const moved = places || ["phrases", "fingering"].some((layer) => names.includes(layer) !== document.body.classList.contains(`hide-${layer}`));
    for (const layer of LAYERS) {
        document.body.classList.toggle(`hide-${layer}`, names.includes(layer));
    }
    // Hidden signs and digits have no size to be placed by, and the rest stands clear of those that show.
    if (moved) {
        placePhrases();
    }
    return [...LAYERS, "places"].filter((layer) => names.includes(layer));
}
