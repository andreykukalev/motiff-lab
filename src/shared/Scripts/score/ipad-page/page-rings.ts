// A fact chosen in the Insights stream (0018 section 6) rings its places on the iPad's score page (`highlight`), as the web
// app's score view did: the notes turn cobalt with a box round each notehead, and the first comes into view («По
// страницам»: the view that holds it opens).
import { highlightedIds } from "../score-timeline.js";
import type { PageCommands } from "../page-contract.js";
import { state } from "./page-state.js";
import { showPlace } from "./page-turning.js";
import { standsFor } from "./page-guitar.js";
import { isClosed } from "./page-closed-state.js";

/** The notes ringed for the fact chosen. */
let ringed = new Set<string>();

/**
 * The places of a fact chosen in the Insights stream, each { onset, end, noteIds }, as music-core gives them: their
 * engraved notes turn cobalt with a box round each notehead, and with `scroll` the first is brought into view. A place
 * without notes, such as a phrase or a silence, rings every note and rest in its stretch of time. Engraved ids are
 * music-core's, a tied note's later pieces with "-2", "-3", … (GeneratedNotation), and on a guitar version's tablature
 * the note's with "tab-" (`standsFor`), so a guitar fact's places ring there too. Empty places clear the rings.
 * Notes closed (v1.18, page-closed.ts) are neither coloured nor ringed while they are. Returns how many notes are ringed.
 */
export function highlight({ places, scroll }: Parameters<PageCommands["highlight"]>[0]): number {
    for (const id of ringed) {
        document.getElementById(id)?.classList.remove("highlight");
    }
    const timeline = state.timeline;
    const chosen = places ?? [];
    const ringing = new Set<string>();
    if (timeline !== null && chosen.length > 0) {
        const ids = new Set(chosen.flatMap((place) => place.noteIds ?? []));
        const stretches = chosen.filter((place) => (place.noteIds ?? []).length === 0).map((place) => ({ start: place.onset, end: place.end, notes: [] }));
        for (const id of highlightedIds(timeline, stretches, () => undefined)) {
            ringing.add(id);
        }
        for (const span of timeline.spans) {
            if (standsFor(span.id, ids)) {
                ringing.add(span.id);
            }
        }
    }
    ringed = ringing;
    drawRings();
    const first = scroll ? document.querySelector<HTMLElement>("body > .ring") : null;
    if (first !== null) {
        bringIntoView(first);
    }
    return ringed.size;
}

/**
 * Brings a mark over the pages into view (a ring, a sign's frame; its page in `data-page`): «По страницам» opens the view
 * it is on, across the row (decision 22); «Лентой» scrolls to it when it is off the screen.
 */
export function bringIntoView(mark: HTMLElement): void {
    const box = mark.getBoundingClientRect();
    if (!showPlace(Number(mark.dataset.page), box.top + window.scrollY, box.bottom + window.scrollY)
        && (box.top < 0 || box.bottom > window.innerHeight)) {
        window.scrollTo({ top: window.scrollY + box.top - window.innerHeight / 3, behavior: "smooth" });
    }
}

/** The notes ringed coloured and boxed, but for those closed now (page-closed.ts): after a fact chosen, and as notes close or open. */
export function drawRings(): void {
    for (const id of ringed) {
        const classes = document.getElementById(id)?.classList;
        if (isClosed(id)) {
            classes?.remove("highlight");
        } else {
            classes?.add("highlight");
        }
    }
    placeRings();
}

/** New pages ring nothing. */
export function forgetRings(): void {
    ringed = new Set();
}

/** The boxes round the ringed noteheads, in the document's pixels, in reading order; again whenever the pages move. */
export function placeRings(): void {
    for (const old of document.querySelectorAll("body > .ring")) {
        old.remove();
    }
    const boxes: { box: DOMRect; page: number }[] = [];
    for (const id of ringed) {
        const element = document.getElementById(id);
        if (element === null || element.closest("#focus") || isClosed(id)) {
            continue;
        }
        // The box goes round the notehead, not the stem, so neighbouring notes keep their own boxes.
        const box = (element.querySelector("g.notehead") ?? element).getBoundingClientRect();
        if (box.width > 0) {
            boxes.push({ box, page: Number(element.closest<HTMLElement>(".page")?.dataset.page) || 1 });
        }
    }
    // In reading order, page by page: «По страницам» lays the pages in one row, at one height.
    boxes.sort((a, b) => a.page - b.page || a.box.top - b.box.top || a.box.left - b.box.left);
    for (const { box, page } of boxes) {
        const ring = document.createElement("span");
        ring.className = "ring";
        ring.dataset.page = String(page);
        ring.setAttribute("aria-hidden", "true");
        ring.style.left = `${box.left + window.scrollX - 3}px`;
        ring.style.top = `${box.top + window.scrollY - 3}px`;
        ring.style.width = `${box.width + 6}px`;
        ring.style.height = `${box.height + 6}px`;
        document.body.append(ring);
    }
}
