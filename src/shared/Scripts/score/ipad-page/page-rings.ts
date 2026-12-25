// The places the app shows in the notes on the iPad's score page (`highlight`): the beginning and its returns, the bars an
// answer names, a fact's places. Each lies in a dashed frame in the app's colour, one on every system it touches (canvas
// B-07b; Web/score.css `.ring`), clear of its noteheads, and the first comes into view («По страницам»: the view that holds
// it opens). The frames lie over the pages and engrave nothing.
import { token } from "../../layout/tokens.js";
import { overlayMark } from "../playheads.js";
import type { FactPlace, PageCommands } from "../page-contract.js";
import type { Run, ScoreGeometry } from "../score-geometry.js";
import { setBox } from "../selection-boxes.js";
import { highlightedIds, type ScoreTimeline } from "../score-timeline.js";
import { state } from "./page-state.js";
import { selection } from "./page-selection.js";
import { goThere, goTo } from "./page-top.js";
import { showPlace } from "./page-turning.js";
import { standsFor } from "./page-guitar.js";
import { isClosed } from "./page-closed-state.js";

const RING_CLASS = "ring";

/** The places shown, each with the ids of its engraved notes and rests. */
let ringed: { place: FactPlace; ids: readonly string[] }[] = [];

/**
 * Shows the places, each { onset, end, noteIds }, as music-core gives them; none takes the frames away. With `scroll` the
 * first is brought into view. Engraved ids are music-core's, a tied note's later pieces with "-2", "-3", … (GeneratedNotation),
 * and on a guitar version's tablature the note's with "tab-" (`standsFor`). Answers how many frames are there to be seen.
 */
export function highlight({ places, scroll }: Parameters<PageCommands["highlight"]>[0]): number {
    const timeline = state.timeline;
    ringed = timeline === null ? [] : (places ?? []).map((place) => ({ place, ids: engravedOf(place, timeline) }));
    placeRings();
    if (scroll) {
        goThere(() => frames().slice(0, 1).forEach(bringIntoView));
    }
    return frames().filter((frame) => frame.getBoundingClientRect().width > 0).length;
}

function frames(): HTMLElement[] {
    return [...document.querySelectorAll<HTMLElement>(`body > .${RING_CLASS}`)];
}

/** The engraved notes of a place; of one without notes of its own, such as a phrase or a silence, all that starts in its stretch. */
function engravedOf(place: FactPlace, timeline: ScoreTimeline): string[] {
    if ((place.noteIds ?? []).length === 0) {
        return [...highlightedIds(timeline, [{ start: place.onset, end: place.end, notes: [] }], () => undefined)];
    }
    const ids = new Set(place.noteIds);
    return timeline.spans.filter((span) => standsFor(span.id, ids)).map((span) => span.id);
}

/**
 * Brings a mark over the pages into view (a place's frame, a sign's; its page in `data-page`): «По страницам» opens the view
 * it is on, across the row (decision 22); «Лентой» scrolls to it when it is off the screen.
 */
export function bringIntoView(mark: HTMLElement): void {
    const box = mark.getBoundingClientRect();
    if (!showPlace(Number(mark.dataset.page), box.top + window.scrollY, box.bottom + window.scrollY)
        && (box.top < 0 || box.bottom > window.innerHeight)) {
        goTo(window.scrollY + box.top - window.innerHeight / 3);
    }
}

/** New pages show no place. */
export function forgetRings(): void {
    ringed = [];
}

/** The frames where the places are on the pages now, in the document's pixels; again whenever the pages move or notes close or open. */
export function placeRings(): void {
    for (const old of frames()) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    const round = Number.parseFloat(token("polka-space-sm")) || 0;
    for (const { place, ids } of ringed) {
        for (const run of framesOf(geometry, place, ids, round)) {
            const ring = overlayMark(RING_CLASS);
            ring.dataset.page = String(run.page);
            setBox(ring, run);
            ring.hidden = false;
            document.body.append(ring);
        }
    }
}

/**
 * A place's frames, one on each system: its bars, over the staves of the notes it names, cut where it starts and ends inside a
 * bar as the selection's band is, `round` clear of its notes above and below. Notes closed now (page-closed.ts) do not
 * widen it: that would tell their height.
 */
function framesOf(geometry: ScoreGeometry, place: FactPlace, ids: readonly string[], round: number): Run[] {
    const notes = ids.flatMap((id) => geometry.note(id) ?? []);
    // Only a place that names its notes keeps to their staves: bars are of all of them, a hand that rests too.
    const named = (place.noteIds ?? []).length > 0 && notes.length > 0;
    const runs = geometry.band(place.onset, place.end, round, named ? notes.map((note) => note.staff) : undefined);
    const [from, to] = [geometry.barAt(place.onset), geometry.barAt(place.end - 1)];
    return runs.map((run) => {
        const open = notes.filter((note) => geometry.bars[note.bar].system === run.system && !isClosed(note.id));
        return {
            ...run,
            left: run.first && from !== undefined ? selection.beats.lineX(from, place.onset) : run.left,
            // Where the piece's last bar ends the pages do not know: a place there takes it whole.
            right: run.last && to !== undefined && Number.isFinite(to.end) ? selection.beats.lineX(to, place.end) : run.right,
            top: Math.min(run.top, ...open.map((note) => note.top - round)),
            bottom: Math.max(run.bottom, ...open.map((note) => note.bottom + round)),
        };
    });
}
