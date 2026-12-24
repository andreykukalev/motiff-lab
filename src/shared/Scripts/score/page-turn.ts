// «Вид страницы» (decision record 0036 section 3, the spec score-reading section 4): how the pages turn and how large they
// show. «По страницам» shows one view at a time, a page or two side by side, and a turn shows the next view at once; two
// side by side turn one page at a time (1–2 → 2–3, answer 3а); one page whole shows the next one's top half first («Половина
// страницы заранее»), and while the music plays the view follows it. «Лентой» is the continuous document of before. Pure: the
// iPad's page applies it (ipad-page/page-turning.ts). The PDF keeps the same rules in Swift (PdfTurn, Pdf/PdfPaging.swift):
// one case table, tests/contracts/page-turn.json, checks both copies.

/** How the pages go by: one view at a time, or the continuous document. */
export type PageTurning = "pages" | "scroll";

/** How large a view shows: a page whole in the room, a page across its width (scrolled within itself), two pages whole. */
export type PageSize = "page" | "width" | "two";

/** What the app chose in «Вид страницы» for the screen's shape (Swift's PageViewSettings.Shown), and the half page ahead. */
export interface PageView {
    turning: PageTurning;
    size: PageSize;
    ahead: boolean;
}

/** The view as the page reads what it is told; anything else is the continuous document at a page's size, no half ahead. */
export function pageViewOf(given: { turning?: unknown; size?: unknown; ahead?: unknown } | null | undefined): PageView {
    const turning: PageTurning = given?.turning === "pages" ? "pages" : "scroll";
    const size: PageSize = given?.size === "width" || given?.size === "two" ? given.size : "page";
    return { turning, size, ahead: given?.ahead === true };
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

/**
 * The view the row comes to rest on: the one `nearest` the room's middle when the player moved the row (a finger, a
 * wheel), else the one `shown`. A scroll nobody made (the browser snapping again after a new layout, as on a turn of the
 * iPad) never turns the pages.
 */
export function restingView(nearest: number, shown: number, byHand: boolean): number {
    return byHand ? nearest : shown;
}

/** What a page holds from top to bottom, in order: its systems on the notes, its bands of ink on a PDF's page. */
export interface Span {
    top: number;
    bottom: number;
}

/** What shows of the notes as a place is brought into it: its top and height, and how far down a place's staves come to rest. */
export interface Resting {
    top: number;
    room: number;
    reading: number;
}

/**
 * The view's top for a `place`, the staves gone to or played: they come to rest at the reading line. In a room too low for
 * the whole system under it (the raised panel leaves one system, issue #1228) the system, `line` with all that belongs
 * to it, shows whole instead: its foot at the room's, and its top never above the view's.
 */
export function restingTop(place: Span, line: Span, { room, reading }: Omit<Resting, "top">): number {
    return Math.min(line.top, Math.max(place.top - reading, line.bottom - room));
}

/**
 * Whether the view shows `place` well enough to stay as it is: its staves no nearer the view's top than the reading line,
 * give or take, and within `share` of the room, and its system whole over the room's foot; in a room too low for that,
 * its whole system.
 */
export function placeSeen(place: Span, line: Span, view: Resting, share = 1): boolean {
    if (line.bottom - view.room > place.top - view.reading) {
        return line.top >= view.top - 1 && line.bottom <= view.top + view.room + 1;
    }
    const staves = place.top - view.top;
    return staves >= view.reading - 16 && staves <= view.room * share && line.bottom - view.top <= view.room;
}

/**
 * «Половина страницы заранее» (spec §4.1): where the halves of a page from `top` to `bottom` part, between its `spans`,
 * at the middle of the gap nearest the page's middle; null where nothing parts (a page of one system), which then turns
 * whole.
 */
export function halfLine(spans: readonly Span[], top: number, bottom: number): number | null {
    const middle = (top + bottom) / 2;
    let line: number | null = null;
    for (let index = 1; index < spans.length; index++) {
        const gap = { top: spans[index - 1].bottom, bottom: spans[index].top };
        const at = (gap.top + gap.bottom) / 2;
        if (gap.bottom > gap.top && (line === null || Math.abs(at - middle) < Math.abs(line - middle))) {
            line = at;
        }
    }
    return line;
}

/**
 * How far down the next page shows above the `line` in its top half: to the middle of the gap after the last of its
 * `spans` that ends above the line, no lower than the line, so no system shows cut; the line itself when none reaches
 * it. Null where one crosses the line and none ends above it: the half would cut through it, so the page turns whole.
 */
export function aheadCut(spans: readonly Span[], line: number): number | null {
    const last = spans.reduce((found, span, index) => (span.bottom <= line ? index : found), -1);
    if (last < 0) {
        return spans.some((span) => span.top < line && span.bottom > line) ? null : line;
    }
    const next = spans[last + 1];
    return next === undefined ? line : Math.min(line, (spans[last].bottom + next.top) / 2);
}

/**
 * «Половина страницы заранее» over what shows of a page from `top` to `bottom`: the page itself where it is whole in the
 * room, the room on the last screen of a page across the width (Andrei, 2026-12-17: the half works in both sizes). The
 * `line` parts the page's `spans` that show there, nearest the middle of what shows (`halfLine`); the `next` page's
 * spans lie `shift` lower, where they show once its top comes to `top`, and show uncut down to `cut` (`aheadCut`). Null
 * where nothing parts or the half would cut a system: then the page turns whole.
 */
export function aheadHalves(spans: readonly Span[], next: readonly Span[], top: number, bottom: number, shift: number): { line: number; cut: number } | null {
    const line = halfLine(spans.filter((span) => span.bottom > top && span.top < bottom), top, bottom);
    const cut = line === null ? null : aheadCut(next.map((span) => ({ top: span.top + shift, bottom: span.bottom + shift })), line);
    return line === null || cut === null ? null : { line, cut };
}

/**
 * A «forward» (`by` 1) or a «back» (-1) with the half page ahead (spec §4.1): forward first shows the next page's top
 * half (`half`) where it may (`ahead`: one page on the screen, whole or at its last screen, a next one, a line), then the next page whole
 * (`turn` 1); back from the half shows the page whole again, else the page before whole (E-score-20). `turn` is what is
 * left to turn after it.
 */
export function aheadStep(half: boolean, by: number, ahead: boolean): { half: boolean; turn: number } {
    if (by > 0) {
        return half || !ahead ? { half: false, turn: 1 } : { half: true, turn: 0 };
    }
    if (by < 0) {
        return half ? { half: false, turn: 0 } : { half: false, turn: -1 };
    }
    return { half, turn: 0 };
}

/** What a view in «По страницам» shows: its first page, from 1, and whether the next page's top half is over it. */
export interface Shown {
    first: number;
    half: boolean;
}

/**
 * Where the view goes as the music plays on `page` (from 1) of `count` (spec §4.1, «При игре приложение листает само»):
 * two side by side shift by one page once it plays on the right one; one page shows the page it plays on, with the next
 * page's top half over it while the music is in its lower half (`lower`, where `ahead` lets it: the line of the page it
 * plays on), so a page the music jumps to (a repeat, a loop, a da capo) shows at once as it would have been reached.
 */
export function followed(shown: Shown, page: number, lower: boolean, count: number, size: PageSize, ahead: boolean): Shown {
    if (pagesPerView(size, count) > 1) {
        return { first: page === shown.first ? shown.first : viewStart(page, count, size), half: false };
    }
    return { first: viewStart(page, count, size), half: ahead && lower && page < count };
}

/** A place on the pages: across the row and down it, in the document's pixels, on page `page` (from 1). */
export interface RowPlace {
    x: number;
    page: number;
    top: number;
}

/**
 * Whether every one of `places` (the playhead; the runs of a selection, each by its middle) is out of sight while the
 * pages turn: beside the room from `left`, `width` wide, across the row, or `covered` by the next page's top half
 * (page-ahead.ts `aheadCovers`). The chip back to the playhead comes then (E-score-21), and the selection's menu goes
 * until the view holding it shows (E-score-26). False with none.
 */
export function outOfSight(places: readonly RowPlace[], left: number, width: number, covered: (page: number, top: number) => boolean): boolean {
    return places.length > 0 && places.every((place) => place.x < left || place.x > left + width || covered(place.page, place.top));
}
