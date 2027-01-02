// The eye of the top bar closed on the iPad's score page (canvas NT-10…NT-12; #1445): what the app added to the notes goes (Web/score.css,
// `data-notes-only`), the engraving and what the musician's hand put there stay: the handwriting, the shading, their finger digits; nothing is engraved
// or laid out again. Unlike sight-reading (page-concert.ts) the page takes its touches. Swift's PolkaNotesOnly owns the eye; a gesture that
// chooses a place opens it here at once, since what it draws has to be seen, and says so (`eyeOpened`).
import type { PageCommands } from "../page-contract.js";
import { post } from "./page-state.js";
import { placePhrases } from "./page-phrases.js";

const EYE_CLOSED = "data-notes-only";

/** Whether the eye is closed: none of the app's marks shows, so none is taken. */
export function eyeClosed(): boolean {
    return document.body.hasAttribute(EYE_CLOSED);
}

/** The eye closed (`on`) or open. */
export function notesOnly({ on }: Parameters<PageCommands["notesOnly"]>[0]): void {
    const was = eyeClosed();
    document.body.toggleAttribute(EYE_CLOSED, on === true);
    if (was && on !== true) {
        // Signs drawn while they were hidden had no width to be placed by.
        placePhrases();
    }
}

/** A gesture began to choose a place: the eye opens, and Swift is told. */
export function openEyeForGesture(): void {
    if (eyeClosed()) {
        notesOnly({ on: false });
        post({ eyeOpened: true });
    }
}
