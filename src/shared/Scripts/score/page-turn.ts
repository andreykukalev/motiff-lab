// «Вид страницы» (decision record 0036 section 3, the spec score-reading section 4): how the pages turn and how large they
// show. «По страницам» shows one view at a time, a page or two side by side, and a turn shows the next view at once; two
// side by side turn one page at a time (1–2 → 2–3, answer 3а). «Лентой» is the continuous document of before. Pure: the
// iPad's page applies it (ipad-page/page-turning.ts). The PDF keeps the same rules in Swift (PdfTurn, Pdf/PdfPaging.swift):
// one case table, tests/contracts/page-turn.json, checks both copies.

/** How the pages go by: one view at a time, or the continuous document. */
export type PageTurning = "pages" | "scroll";

/** How large a view shows: a page whole in the room, a page across its width (scrolled within itself), two pages whole. */
export type PageSize = "page" | "width" | "two";

/** What the app chose in «Вид страницы» for the screen's shape (Swift's PageViewSettings.Shown). */
export interface PageView {
    turning: PageTurning;
    size: PageSize;
}

/** The view as the page reads what it is told; anything else is the continuous document at a page's size. */
export function pageViewOf(given: { turning?: unknown; size?: unknown } | null | undefined): PageView {
    const turning: PageTurning = given?.turning === "pages" ? "pages" : "scroll";
    const size: PageSize = given?.size === "width" || given?.size === "two" ? given.size : "page";
    return { turning, size };
}

/** How many pages a view shows: two side by side when there are two, else one. */
export function pagesPerView(size: PageSize, count: number): number {
    return size === "two" && count > 1 ? 2 : 1;
}

/** The first page of the view that holds `page` (from 1) of `count`: two side by side end at the last page. */
export function viewStart(page: number, count: number, size: PageSize): number {
    const last = Math.max(1, count - pagesPerView(size, count) + 1);
    return Math.min(Math.max(1, Math.round(page)), last);
}

/** The first page of the view `by` views away from the one starting at `first`, one page a view in either size. */
export function turnedTo(first: number, by: number, count: number, size: PageSize): number {
    return viewStart(first + Math.sign(by), count, size);
}

/** The pages a view starting at `first` shows, from 1. */
export function viewPages(first: number, count: number, size: PageSize): { first: number; last: number } {
    const start = viewStart(first, count, size);
    return { first: start, last: Math.min(count, start + pagesPerView(size, count) - 1) };
}

/** Which way a tap turns at `x` across a view `width` wide: -1 within `zone` of its left edge, 1 of its right, else 0. */
export function edgeTurn(x: number, width: number, zone: number): number {
    if (x < zone) {
        return -1;
    }
    return x > width - zone ? 1 : 0;
}

/**
 * Where a «forward» (`by` 1) or a «back» (-1) goes on a view taller than the room («По ширине», or a page with the roll's
 * drawer over its foot): scrolled `top` of `end` (the lowest the view scrolls to), a room `room` high. While more of the
 * view lies that way it scrolls by the room's height, else it turns: forward to the top of the next view, back to the end
 * of the one before, so the music reads on. A page that fits turns at once.
 */
export function withinView(top: number, room: number, end: number, by: number): { turn: number; top: number } {
    const lowest = Math.max(0, end);
    if (by > 0) {
        return top < lowest - 1 ? { turn: 0, top: Math.min(top + room, lowest) } : { turn: 1, top: 0 };
    }
    if (by < 0) {
        return top > 1 ? { turn: 0, top: Math.max(0, top - room) } : { turn: -1, top: lowest };
    }
    return { turn: 0, top: Math.min(Math.max(0, top), lowest) };
}

/** Of views centred at `centres` (in order, the first page's first), the one nearest the room's centre `middle`: from 1. */
export function nearestView(centres: readonly number[], middle: number): number {
    let best = 0;
    centres.forEach((centre, index) => {
        if (Math.abs(centre - middle) < Math.abs(centres[best] - middle)) {
            best = index;
        }
    });
    return best + 1;
}
