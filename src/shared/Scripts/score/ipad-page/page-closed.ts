// Closed notes on the iPad's score page (v1.18 «Сначала сам», plan items 2 and 4): Swift's ClosedNotes, the one owner of
// what is closed, sends the engraved notes to hide (`closed`); the page hides them by the rule of ../closed-notes.ts on its
// pages and on the card in focus, again whenever they are engraved again (a turn of the iPad, «Вид страницы», a new card),
// and its other parts ask it which notes are closed: the notes sounding stay unmarked (page-sounding.ts) and a fact's
// rings leave them (page-rings.ts), while the playhead moves on. What is closed, which hand and what a hint puts back are
// Swift's, never decided here.
import type { PageCommands } from "../page-contract.js";
import { closeNotes, type ClosedStretch, type EngravedElement } from "../closed-notes.js";
import type { ScoreTimeline } from "../score-timeline.js";
import { state } from "./page-state.js";
import { standsFor } from "./page-guitar.js";
import { card, cardScore } from "./page-card.js";
import { drawRings } from "./page-rings.js";

/** What Swift closed last: the piece's notes hidden, the stretch, whether the rhythm shows and the bars' label; null for none. */
let shown: { ids: Set<string>; start: number; end: number; rhythm: boolean; label: string } | null = null;

/**
 * The notes `notes` (the piece's note ids) hidden in the stretch [start, end), or none (no notes): with `rhythm` their
 * stems, beams and rests stay. Every part hidden before shows again first. Returns how many engraved notes hide.
 */
export function closed({ notes, start, end, rhythm, label }: Parameters<PageCommands["closed"]>[0]): number {
    const ids = new Set(notes ?? []);
    shown = ids.size === 0 ? null : { ids, start: start ?? 0, end: end ?? 0, rhythm: rhythm === true, label: label ?? "" };
    const count = drawClosed();
    drawCardClosed();
    drawRings();
    return count;
}

/** Whether an engraved note is closed: a note Swift closed, a tied note's later piece of one. */
export function isClosed(id: string): boolean {
    return shown !== null && standsFor(id, shown.ids);
}

/** The pages' closed notes drawn: after `closed`, and after the pages are engraved again (page-layout.ts `show`). */
export function drawClosed(): number {
    const pages = [...document.querySelectorAll("#pages > .page > svg")] as unknown as EngravedElement[];
    return closeNotes(pages, stretch(state.timeline, 0));
}

/** The card's closed notes drawn: after `closed`, and after a new card (page-card.ts `showCard`). */
export function drawCardClosed(): void {
    const pages = [...cardScore.querySelectorAll(":scope > .card-page > svg")] as unknown as EngravedElement[];
    closeNotes(pages, stretch(card.timeline, card.offset));
}

/** The stretch closed as the rule reads it, on a timeline whose ticks start `offset` into the piece (the card's). */
function stretch(timeline: ScoreTimeline | null, offset: number): ClosedStretch | null {
    if (shown === null) {
        return null;
    }
    const { start, end, rhythm, label } = shown;
    const onsets = new Map((timeline === null ? [] : [...timeline.spans, ...timeline.rests]).map((span) => [span.id, span.onset + offset]));
    return {
        hides: isClosed,
        within: (id) => {
            const onset = onsets.get(id);
            return onset !== undefined && onset >= start && onset < end;
        },
        rhythm,
        label,
    };
}
