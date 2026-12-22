// Closed notes on the iPad's score page (v1.18 «Сначала сам», plan items 2 and 4): Swift's ClosedNotes, the one owner of
// what is closed, sends the engraved notes to hide (`closed`); the page hides them by the rule of ../closed-notes.ts on its
// pages and on the card in focus, again whenever they are engraved again (a turn of the iPad, «Вид страницы», a new card),
// and its other parts ask it which notes are closed: the notes sounding stay unmarked (page-sounding.ts) and a fact's
// rings leave them (page-rings.ts), while the playhead moves on. What is closed, which hand and what a hint puts back are
// Swift's, never decided here.
import type { PageCommands } from "../page-contract.js";
import { closeNotes, type ClosedStretch, type EngravedElement, type EngravedPage } from "../closed-notes.js";
import type { PageGeometry } from "../page-reader.js";
import type { ScoreTimeline } from "../score-timeline.js";
import { state } from "./page-state.js";
import { standsFor } from "./page-guitar.js";
import { card, cardScore } from "./page-card.js";
import { putCountAway } from "./page-count.js";
import { drawRings } from "./page-rings.js";
import { placeMarks } from "./page-head-marks.js";
import { engravedPages } from "./page-layout.js";

/** What Swift closed last: the piece's notes hidden, the stretch and the bars' label; null for none. */
let shown: { ids: Set<string>; start: number; end: number; label: string } | null = null;

/**
 * The notes `notes` (the piece's note ids) hidden in the stretch [start, end), or none (no notes). Every part hidden before
 * shows again first. Returns how many engraved notes hide.
 */
export function closed({ notes, start, end, label }: Parameters<PageCommands["closed"]>[0]): number {
    const ids = new Set(notes ?? []);
    // Nothing closed before nor now (Swift tells it after every render): no part to show again, no walk of the pages.
    if (shown === null && ids.size === 0) {
        return 0;
    }
    shown = ids.size === 0 ? null : { ids, start: start ?? 0, end: end ?? 0, label: label ?? "" };
    const count = closePages();
    closeCard();
    drawRings();
    placeMarks();
    putCountAway(shown !== null);
    return count;
}

/** Whether an engraved note is closed: a note Swift closed, a tied note's later piece of one. */
export function isClosed(id: string): boolean {
    return shown !== null && standsFor(id, shown.ids);
}

/** The pages engraved again (page-layout.ts `show`) closed as before; nothing to do on new pages while nothing is closed. */
export function drawClosed(): void {
    if (shown !== null) {
        closePages();
    }
}

/** A new card in focus (page-card.ts `showCard`) closed as the pages are. */
export function drawCardClosed(): void {
    if (shown !== null) {
        closeCard();
    }
}

/** The pages marked as `shown` says; how many engraved notes hide. */
function closePages(): number {
    return closeNotes(pagesIn(document, "#pages > .page > svg", engravedPages()), stretch(state.timeline, 0));
}

/** The card's pages marked as `shown` says, its ticks counted from `card.offset` in the piece. */
function closeCard(): void {
    closeNotes(pagesIn(cardScore, ":scope > .card-page > svg", card.pages), stretch(card.timeline, card.offset));
}

/** The engraved pages under `root` with what the page read of each when it showed them (`read`, in the same order). */
function pagesIn(root: ParentNode, selector: string, read: readonly PageGeometry[]): EngravedPage[] {
    return [...root.querySelectorAll(selector)].flatMap((svg, index) => {
        const page = read[index];
        return page === undefined ? [] : [{ svg: svg as unknown as EngravedElement, read: page }];
    });
}

/** The stretch closed as the rule reads it, on a timeline whose ticks start `offset` into the piece (the card's). */
function stretch(timeline: ScoreTimeline | null, offset: number): ClosedStretch | null {
    if (shown === null) {
        return null;
    }
    const { start, end, label } = shown;
    const onsets = new Map((timeline === null ? [] : [...timeline.spans, ...timeline.rests]).map((span) => [span.id, span.onset + offset]));
    return {
        hides: isClosed,
        within: (id) => {
            const onset = onsets.get(id);
            return onset !== undefined && onset >= start && onset < end;
        },
        label,
    };
}
