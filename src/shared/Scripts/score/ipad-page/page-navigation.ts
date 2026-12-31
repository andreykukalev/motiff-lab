// Finding places on the iPad's score page: the Contents drawer's Pages tab shows the pages as small pictures (`outline`),
// and a page or a bookmark chosen there is brought into view (`showPage`, `reveal`); PDF | Notes leads between a PDF's
// pages and the notes (0023: `firstTickOn`, `showTick`) and keeps the view's place across a new layout (#511 section 10:
// `placeAt`, `lineAt`, `standAt`).
import { anchorAt, anchorOf, lineOf, systemSpans, type ViewAnchor } from "../view-anchor.js";
import type { PageCommands, PageOutline, PagePoint } from "../page-contract.js";
import { pictureHeight } from "../page-shape.js";
import { READING_LINE_PX, state } from "./page-state.js";
import { engravedPages, inView } from "./page-layout.js";
import { besideView, showPlace, showView, turningPages, zoomed } from "./page-turning.js";
import { goThere, goTo } from "./page-top.js";
import { layOutWithoutOver } from "./page-kept-line.js";
import { travel } from "./page-travel.js";
import { markGoneTo } from "./page-gone-to.js";
import { drawn } from "./page-pictures.js";
import { lineAround, topFor } from "./page-whole-line.js";
import { placeSeen } from "../page-turn.js";

/**
 * The pages as the Contents drawer's Pages tab shows them: each { page, start, end, image }, its stretch of the piece in
 * ticks and its picture as a PNG `width` pixels wide, drawn in the page's ink on its paper; a page whose picture cannot be
 * drawn comes without one.
 */
export async function outline({ width }: Parameters<PageCommands["outline"]>[0]): Promise<PageOutline[]> {
    const geometry = state.geometry;
    if (geometry === null) {
        return [];
    }
    const style = getComputedStyle(document.documentElement);
    const ink = style.getPropertyValue("--notation").trim() || "black";
    const paper = style.getPropertyValue("--paper").trim() || "white";
    const pages: PageOutline[] = [];
    for (const [index, svg] of state.svgs.entries()) {
        const bars = geometry.bars.filter((bar) => bar.page === index + 1);
        if (bars.length === 0) {
            continue;
        }
        const start = Math.min(...bars.map((bar) => bar.tick));
        const end = Math.max(...bars.map((bar) => (Number.isFinite(bar.end) ? bar.end : Number.MAX_SAFE_INTEGER)));
        pages.push({ page: index + 1, start, end, image: await picture(svg, width, ink, paper) });
    }
    return pages;
}

/** A page drawn as a PNG on its paper, as a data URL; "" when it cannot be drawn. */
async function picture(svg: string, width: number, ink: string, paper: string): Promise<string> {
    try {
        // The page's own shape: A4, or the room's for pages laid out for the screen.
        return await drawn(svg, width, pictureHeight(width, engravedPages()), ink, paper);
    } catch {
        return "";
    }
}

/**
 * Brings a page to the top of the view, under the bar; at once when `instant`, as the notes open there (#533 6). «По
 * страницам» shows the view that holds it (page-turning.ts).
 */
export function showPage({ page, instant = false }: Parameters<PageCommands["showPage"]>[0]): boolean {
    if (turningPages()) {
        let shown = false;
        const show = (): void => { shown = showView(page); };
        if (instant) {
            show();
        } else {
            travel(show);
        }
        return shown;
    }
    const element = document.querySelector(`#pages > .page[data-page="${page}"]`);
    if (element === null) {
        return false;
    }
    const top = element.getBoundingClientRect().top + window.scrollY - parseFloat(getComputedStyle(document.body).paddingTop);
    if (instant) {
        window.scrollTo({ top: Math.max(0, top), behavior: "instant" });
    } else {
        goTo(Math.max(0, top));
    }
    return true;
}

/**
 * Brings the bar that holds `start` into view, a third of the way down, unless its system is in view already. «По страницам» opens
 * the view that holds its page instead (page-turning.ts `showPlace`), so a resume point, the selection, a mark or a place
 * gone to never lies beside the room or under the next page's top half.
 */
export function reveal({ start }: Parameters<PageCommands["reveal"]>[0]): boolean {
    if (state.geometry?.barAt(start) === undefined) {
        return false;
    }
    const [across, down] = [window.scrollX, window.scrollY];
    goThere(() => showBar(start));
    if (window.scrollX !== across || window.scrollY !== down) {
        markGoneTo(start);
    }
    return true;
}

/** The bar that holds `start`, where the pages are laid out now, brought into view. */
function showBar(start: number): void {
    const bar = state.geometry?.barAt(start);
    if (bar === undefined || showPlace(bar.page, bar.top, bar.bottom)) {
        return;
    }
    const room = window.innerHeight;
    if (!placeSeen(bar, lineAround(bar, bar.page), { top: window.scrollY, room, reading: READING_LINE_PX })) {
        goTo(topFor(bar, room, bar.page, room / 3));
    }
}

/**
 * The bar of a step the stylus takes back or does again, at `start`: brought into view (`reveal`) unless its staves are there.
 * Answers whether the sheet goes there; zoomed in, where a scroll of the page's own moves nothing, the bar's middle in the
 * document's pixels unless that is in view, for Swift to move the sheet to.
 */
export function showStep({ start }: Parameters<PageCommands["showStep"]>[0]): boolean | PagePoint {
    const bar = state.geometry?.barAt(start);
    const view = window.visualViewport;
    if (bar !== undefined && view && zoomed()) {
        const middle = { x: (bar.left + bar.right) / 2, y: (bar.top + bar.bottom) / 2 };
        const inView = middle.x >= view.pageLeft && middle.x <= view.pageLeft + view.width
            && middle.y >= view.pageTop && middle.y <= view.pageTop + view.height;
        return inView ? false : middle;
    }
    const seen = bar !== undefined && bar.top >= window.scrollY && bar.bottom <= window.scrollY + window.innerHeight
        && !besideView([{ x: (bar.left + bar.right) / 2, page: bar.page, top: bar.top }]);
    return !seen && reveal({ start });
}

/** Where the notes on a page (from 1) start: its first bar's tick, or null. PDF | Notes leads from it to the PDF's page (0023). */
export function firstTickOn({ page }: Parameters<PageCommands["firstTickOn"]>[0]): number | null {
    const ticks = (state.geometry?.bars ?? []).filter((bar) => bar.page === page).map((bar) => bar.tick);
    return ticks.length > 0 ? Math.min(...ticks) : null;
}

/** Brings the page a place in the piece is on to the top, under the bar, as the PDF's pages lead to the notes (0023). */
export function showTick({ tick, instant = false }: Parameters<PageCommands["showTick"]>[0]): boolean {
    const bars = state.geometry?.bars ?? [];
    const before = bars.filter((bar) => bar.tick <= tick);
    const bar = before.length > 0 ? before.reduce((latest, candidate) => (candidate.tick > latest.tick ? candidate : latest)) : bars[0];
    return bar === undefined ? false : showPage({ page: bar.page, instant });
}

/**
 * Where the view is, as a place in the notes that survives a new layout (PDF | Notes, #511 section 10): the system a line of
 * the document crosses, by the tick of its first bar, and how far into it the line is; while the pages turn, a system of
 * the view's first page, so that of two side by side the view begins with the left one, whose title puts its lines lower
 * (#1374). Swift reads the line from its scroll view (`y`, in the document's pixels) and keeps the place while
 * the PDF is shown; null before the pages are laid out.
 */
export function placeAt({ y }: Parameters<PageCommands["placeAt"]>[0]): ViewAnchor | null {
    const geometry = state.geometry;
    const { first } = inView();
    return geometry ? anchorAt(systemSpans(geometry.systems, geometry.bars, turningPages() ? { first, last: first } : undefined), y) : null;
}

/** The line of the document a place kept by `placeAt` lies at now, in the document's pixels, for Swift to scroll to; or null. */
export function lineAt(place: unknown): number | null {
    const geometry = state.geometry;
    const anchor = anchorOf(place);
    return geometry && anchor ? lineOf(systemSpans(geometry.systems, geometry.bars), anchor) : null;
}

/**
 * «По страницам»: the notes laid out again come back with the bar the view began at still at its top, a place kept by
 * `placeAt`: on the same line where that was, else the line that holds the bar now whole, a page's first line from the page's
 * own top; only a view taller than the room scrolls so. With `y` the place itself stands so far below the view's top, as the
 * same line stood on the PDF (#1352). False where the notes have no such bar.
 */
export function standAt(place: unknown): boolean {
    // The clean paper over the pages was for a line of the former ones.
    layOutWithoutOver(0);
    const geometry = state.geometry;
    const anchor = anchorOf(place);
    const bar = anchor === null ? undefined : geometry?.barAt(anchor.key);
    if (geometry === null || anchor === null || bar === undefined) {
        return false;
    }
    const lines = systemSpans(geometry.systems, geometry.bars, { first: bar.page, last: bar.page });
    const { y } = place as { y?: unknown };
    if (typeof y === "number" && Number.isFinite(y)) {
        return showView(bar.page, Math.max(0, (lineOf(lines, anchor) ?? 0) - y));
    }
    const same = lines.some((line) => line.key === anchor.key);
    const begins = bar.top <= Math.min(...lines.map((line) => line.top));
    return showView(bar.page, same ? (lineOf(lines, anchor) ?? 0) : begins ? 0 : lineAround(bar, bar.page).top);
}
