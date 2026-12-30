// The notes stand on their new lines and wait for their marks (page-lines-motion.ts): whether the musician moved them meanwhile,
// by a finger, a turn or a place gone to. Then they stay where the musician brought them. What the page itself moves as its
// marks come is told here (`ownMove`), and any other move of the view is the musician's.
import { newRoom } from "./page-top.js";
import { pagesOfView } from "./page-turning.js";

interface Stand {
    page: number | undefined;
    x: number;
    y: number;
}

/** Where the notes stand as the page left them; null while none wait. */
let stands: Stand | null = null;
let moved = false;

function standNow(): Stand {
    return { page: pagesOfView()?.first, x: window.scrollX, y: window.scrollY };
}

/** The notes wait from now on, where they stand; every scroll is looked at as it comes, before another room can hide it. */
export function waitHere(): void {
    stands = standNow();
    moved = false;
    window.addEventListener("scroll", movedMeanwhile, { passive: true });
}

/** They wait no more. */
export function waitNoMore(): void {
    stands = null;
    moved = false;
    window.removeEventListener("scroll", movedMeanwhile);
}

/** Whether the musician moved the notes since they began to wait. In another room, not laid out for yet, the browser moves them itself. */
export function movedMeanwhile(): boolean {
    if (stands !== null && !moved && !newRoom()) {
        const now = standNow();
        moved = now.page !== stands.page || Math.abs(now.x - stands.x) > 1 || Math.abs(now.y - stands.y) > 1;
    }
    return moved;
}

/** `lay` moves the notes for the page itself: that is no move of the musician's. */
export function ownMove(lay: () => void): void {
    movedMeanwhile();
    lay();
    if (stands !== null) {
        stands = standNow();
    }
}
