// What of the piece the screen shows, told to Swift as it changes (`sheet`) for the frame of the piece's map, and the sheet
// led by that frame (`showStretch`; the rule: ../sheet-stretch.ts). The lines are measured once for each layout: as the notes
// scroll only the view's edges are read.
import { linesRead, type SheetLine, type SheetView, stretchIn, topOf } from "../sheet-stretch.js";
import type { PageCommands, PagePoint } from "../page-contract.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { post, state } from "./page-state.js";
import { pagesOfView, showView, turningPages, zoomed } from "./page-turning.js";
import { turnedByHand } from "./page-following.js";
import { scrollView } from "./page-top.js";

/** Pages side by side: a view of the row while the pages turn, a row of the document in «Лентой». */
interface Row {
    /** Its first page, from 1, whether another stands beside it, and its left edge and middle in the document's pixels. */
    page: number;
    wide: boolean;
    left: number;
    middle: number;
    lines: SheetLine[];
}

/** The rows of the layout they were measured in. */
let measured: { geometry: ScoreGeometry; rows: Row[] } | null = null;
let told = "";
let telling = 0;

/** The rows of pages as they are laid out now. */
function rows(): Row[] {
    const geometry = state.geometry;
    if (geometry === null) {
        return [];
    }
    if (measured?.geometry !== geometry) {
        measured = { geometry, rows: measure(geometry) };
    }
    return measured.rows;
}

function measure(geometry: ScoreGeometry): Row[] {
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")].map((page) => page.getBoundingClientRect());
    const end = pieceEnd();
    return groups(pages).map(({ first, last }) => {
        const [one, other] = [pages[first - 1], pages[last - 1]];
        return {
            page: first, wide: last > first, left: one.left + window.scrollX, middle: (one.left + other.right) / 2 + window.scrollX,
            lines: linesOf(geometry, first, last, one.top + window.scrollY, end),
        };
    }).filter((row) => row.lines.length > 0);
}

/** The pages of each row, from 1: while the pages turn of each view there is, and two views of a pair each share a page. */
function groups(pages: readonly DOMRect[]): { first: number; last: number }[] {
    const all: { first: number; last: number }[] = [];
    for (const index of pages.keys()) {
        const page = index + 1, view = pagesOfView(page);
        if (view !== undefined) {
            if (view.first === page) {
                all.push(view);
            }
        } else if (index > 0 && Math.abs(pages[index].top - pages[index - 1].top) < 2) {
            all[all.length - 1].last = page;
        } else {
            all.push({ first: page, last: page });
        }
    }
    return all;
}

/** Where the last note or rest ends: the last bar's own end is not known (score-geometry.ts). */
function pieceEnd(): number {
    const timeline = state.timeline;
    return [...(timeline?.spans ?? []), ...(timeline?.rests ?? [])].reduce((end, span) => Math.max(end, span.end), 0);
}

/** The lines of a row's pages `one` to `other`, the first from the page's own `top`; of two pages side by side one, as high as both. */
function linesOf(geometry: ScoreGeometry, one: number, other: number, top: number, pieceEnd: number): SheetLine[] {
    const lines = geometry.systems.filter((system) => system.page >= one && system.page <= other && system.bars.length > 0).map((system) => {
        const bars = system.bars.map((index) => geometry.bars[index]);
        const start = Math.min(...bars.map((bar) => bar.tick));
        const end = Math.max(...bars.map((bar) => (Number.isFinite(bar.end) ? bar.end : Math.max(pieceEnd, bar.tick + 1))));
        return { start, end, top: system.top, bottom: system.bottom, from: system.top };
    }).sort((a, b) => a.start - b.start);
    if (lines.length === 0) {
        return [];
    }
    if (other > one) {
        const [tops, bottoms] = [lines.map((line) => line.top), lines.map((line) => line.bottom)];
        return [{ start: lines[0].start, end: lines[lines.length - 1].end, top: Math.min(...tops), bottom: Math.max(...bottoms), from: top }];
    }
    lines[0].from = top;
    return lines;
}

/** The lines the screen can show now: while the pages turn those of the view, zoomed in of the nearest one; «Лентой» all. */
function linesNow(): SheetLine[] {
    const all = rows();
    if (!turningPages()) {
        return all.flatMap((row) => row.lines);
    }
    const view = window.visualViewport;
    if (zoomed() && view) {
        const middle = view.pageLeft + view.width / 2;
        return all.reduce<Row | null>((near, row) => (near === null || Math.abs(row.middle - middle) < Math.abs(near.middle - middle) ? row : near), null)?.lines ?? [];
    }
    return all.find((row) => row.page === pagesOfView()?.first)?.lines ?? [];
}

/** The view's top and foot in the document's pixels, by a pinch too. */
function edges(): { top: number; bottom: number } {
    const view = window.visualViewport;
    const top = zoomed() && view ? view.pageTop : window.scrollY;
    return { top, bottom: top + (view?.height ?? window.innerHeight) };
}

/** Tells Swift what of the piece shows now, when that is another stretch than it was told. */
export function reportSheet(): void {
    const { top, bottom } = edges();
    const lines = linesNow();
    const stretch = stretchIn(lines, top, bottom), read = linesRead(lines, top, bottom);
    if (stretch === null || read === null) {
        return;
    }
    const sheet: SheetView = { start: Math.round(stretch.start), end: Math.round(stretch.end), from: read.start, to: read.end };
    const key = `${sheet.start} ${sheet.end} ${sheet.from} ${sheet.to}`;
    if (key !== told) {
        told = key;
        post({ sheet });
    }
}

/** Other pages are there: what shows is told again. */
export function forgetSheet(): void {
    told = "";
}

/** A pinch and a finger on a zoomed sheet move the view without a scroll of the document's. */
export function listenSheetView(): void {
    for (const name of ["resize", "scroll"] as const) {
        window.visualViewport?.addEventListener(name, () => {
            window.cancelAnimationFrame(telling);
            telling = window.requestAnimationFrame(reportSheet);
        });
    }
}

/** The row a stretch brings: the one with its middle, of pairs the nearest its start; at an end of the piece the row there, however short. */
function rowFor(all: readonly Row[], start: number, end: number): Row | undefined {
    const last = all[all.length - 1];
    if (all.length === 0 || start <= all[0].lines[0].start) {
        return all[0];
    }
    if (end >= last.lines[last.lines.length - 1].end - 1) {
        return last;
    }
    const away = (each: Row): number => Math.abs(each.lines[0].start - start);
    return all[0].wide && turningPages()
        ? all.reduce((near, each) => (away(each) < away(near) ? each : near))
        : [...all].reverse().find((each) => each.lines[0].start <= (start + end) / 2) ?? all[0];
}

/** The sheet at the stretch the map's frame is led to: «По страницам» the view for it (`rowFor`). */
export function showStretch({ start, end }: Parameters<PageCommands["showStretch"]>[0]): ReturnType<PageCommands["showStretch"]> {
    const all = rows();
    const row = rowFor(all, start, end);
    if (row === undefined) {
        return false;
    }
    turnedByHand();
    const lines = turningPages() ? row.lines : all.flatMap((each) => each.lines);
    const top = topOf(lines, start) ?? 0;
    const view = window.visualViewport;
    if (zoomed() && view) {
        return zoomedTo(row, top, view.pageLeft + view.width / 2, all);
    }
    if (turningPages()) {
        return showView(row.page, top);
    }
    scrollView({ top });
    return true;
}

/** Zoomed in: as far across the row's pages as the view is across those it shows. */
function zoomedTo(row: Row, top: number, middle: number, all: readonly Row[]): PagePoint {
    const view = window.visualViewport;
    const now = turningPages() ? all.reduce((near, each) => (Math.abs(each.middle - middle) < Math.abs(near.middle - middle) ? each : near), row) : row;
    return { x: (view?.pageLeft ?? 0) + row.left - now.left, y: top };
}
