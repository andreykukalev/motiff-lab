// The sheet over «Падающие ноты» on the iPad's score page (behavior.md, 4.4.9; the rules: ../fall-sheet.ts): two lines stand over
// the panel, the upper one at the view's top, and the sheet is as wide as they let it be in the room they have. This module
// owns which line that is and the sheet's size. Playing, the line played is the upper one. While a finger holds the panel's edge the
// app carries the page (`fallHold`), which is laid out once. Where the musician scrolled the cursor's line away, the app is told
// what the lanes show meanwhile (`fall`).
import { token } from "../../layout/tokens.js";
import type { FallShape, FallSheet, PageCommands } from "../page-contract.js";
import { type FallLines, fallStops, shareIn, upperLine } from "../fall-sheet.js";
import type { PageGeometry } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { holdView } from "./page-foot.js";
import { handHolds } from "./page-following.js";
import { stoodAt } from "./page-kept-line.js";
import { layout, roomInView, standingPages } from "./page-layout.js";
import { moveFrom } from "./page-motion.js";
import { cursorPlace } from "./page-playheads.js";
import { heard } from "./page-sounding.js";
import { post, state } from "./page-state.js";
import { travel } from "./page-travel.js";
import { keepView, pagesOfView } from "./page-turning.js";
import { lineBox, lineSlack } from "./page-whole-line.js";

/** The sheet as the app has it: over the falling notes of a wide or a tall screen; null for none. */
let shape: FallShape | null = null;
/** The bar the upper line begins with, by its tick: on other lines it is its line. */
let upper = 0;
/** The first bar of the highest two lines shown since the panel opened: the sheet made smaller for them does not grow again. */
let highest = 0;
let lines: FallLines | null = null;
/** The sheet's share of the width now. */
let share = 1;
/** The room as the finger took the panel's edge, the highest since: the sheet keeps its size until it is lower again; null while none holds it. */
let held: number | null = null;
/** The app carried the sheet by `lines` as they were told: laid out by them too, it does not jump as the finger lets go. */
let carried = false;
/** The lines were asked for, and the panel comes next. */
let coming = false;
let told: number | null = null;
let cursorAway = false;
let telling = 0;

/** Whether the sheet is the one over the falling notes. */
export function fallStands(): boolean {
    return shape !== null;
}

/** The page the app moves as the panel comes, goes or changes its height: that of the upper line; undefined where there is no such sheet. */
export function fallPage(): number | undefined {
    return shape === null && !coming ? undefined : state.geometry?.barAt(upper)?.page;
}

/** «Вид страницы» is told with the sheet over the falling notes, or without it: whether that is another view, for which page-turning.ts lays the pages out after it. */
export function setFallSheet(next: FallShape | null): boolean {
    coming = false;
    if (next === shape) {
        return false;
    }
    shape = next;
    held = null;
    carried = false;
    cancelAnimationFrame(telling);
    tell(null);
    document.body.toggleAttribute("data-fall", next !== null);
    return true;
}

/** Other pages are shown: their lines are measured anew. */
export function forgetFallLines(): void {
    lines = null;
    carried = false;
}

/** The lines on the screen that come over the panel, and how large the sheet is in what room. `at`: the line with that bar, wherever it is. */
export function fallLines({ at }: Parameters<PageCommands["fallLines"]>[0]): FallSheet | null {
    const geometry = state.geometry;
    if (geometry === null || geometry.systems.length === 0) {
        return null;
    }
    upper = startOf(geometry, at === undefined ? inSight(geometry) : lineWith(geometry, at));
    highest = upper;
    carried = false;
    lines = measured(geometry);
    coming = shape === null;
    const stops = fallStops(lines, least());
    return { line: lines.line, two: lines.two, most: lines.highest * least(), share, stops };
}

/**
 * A finger holds the panel's edge (`on`): the line on the screen goes to the view's top, and the sheet keeps its size; or none does, and it has its
 * lines' size in the room as it is. `stand`: the two lines told last stand there whole again. Where the panel did not come after all, they are not waited for.
 */
export function fallHold({ on, stand }: Parameters<PageCommands["fallHold"]>[0]): FallSheet | null {
    if (shape === null) {
        coming = false;
        return null;
    }
    if (!on) {
        if (held !== null) {
            held = null;
            layout();
            standUpper();
        } else if (Math.abs(shareNow() - share) * window.innerWidth > 1) {
            standAnew();
        } else if (stand) {
            travel(standUpper);
        }
        return null;
    }
    held = roomInView();
    const sheet = fallLines({});
    carried = true;
    travel(standUpper);
    return sheet;
}

/** The pages get the width of the sheet and lie one right under another; called before they are laid out (page-layout.ts). */
export function sizeFallSheet(): void {
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")];
    if (shape === null) {
        pages.forEach((page) => {
            page.style.width = "";
            page.style.marginTop = "";
        });
        return;
    }
    // Let go, the sheet has the room over the panel's new height; told of another width, the lowest panel may be a few pixels another.
    held = held === null || roomInView() < held - lineSlack() * 2 ? null : Math.max(held, roomInView());
    if (held === null) {
        share = shareNow();
    }
    const over = overlaps(standingPages());
    pages.forEach((page, index) => {
        page.style.width = `${share * 100}vw`;
        page.style.marginTop = `${-(over[index] ?? 0) * share * 100}vw`;
    });
}

/** The share the sheet has in this room by its lines. */
function shareNow(): number {
    return shape === "wide" && lines !== null ? shareIn(roomInView() / window.innerWidth, fallStops(lines, least())) : 1;
}

/** The sheet is laid out for its lines in another size, and is seen going to it. */
function standAnew(): void {
    const page = fallPage();
    const from = page === undefined ? null : stoodAt(page, window.scrollX, window.scrollY);
    layout();
    standUpper();
    if (from !== null) {
        moveFrom(from);
    }
}

/** The lines are measured at the width they have now: whether the sheet's size is another by it, and the pages are to be laid out once more. */
export function refitFallSheet(): boolean {
    if (shape !== "wide" || carried || state.geometry === null || state.geometry.systems.length === 0) {
        return false;
    }
    const was = share;
    lines = measured(state.geometry);
    sizeFallSheet();
    return Math.abs(share - was) * window.innerWidth > 1;
}

/** The upper line stands at the view's top, with room under the notes where they end too soon. */
export function standUpper(): void {
    const geometry = state.geometry;
    if (geometry !== null && geometry.systems.length > 0) {
        const to = topOf(geometry, lineWith(geometry, upper));
        holdView(to);
        keepView(to);
    }
}

/** Where the view's top goes for a place on the line from `top` to `bottom`: that line is the upper one; null where no such sheet is. */
export function fallTopFor(place: { top: number; bottom: number }): number | null {
    const geometry = state.geometry;
    const middle = (place.top + place.bottom) / 2;
    const index = geometry?.systems.findIndex((line) => line.top <= middle && line.bottom >= middle) ?? -1;
    return shape === null || geometry === null || index < 0 ? null : topOf(geometry, pairFrom(geometry, index));
}

/** The music at `tick` goes on to another line: that is the upper one now, seen on its way; a sheet too large for it and the next is made smaller. */
export function followOnFallSheet(tick: number): number | null {
    const geometry = state.geometry;
    if (geometry === null || geometry.systems.length === 0) {
        return null;
    }
    const index = lineWith(geometry, tick);
    if (Math.abs(topOf(geometry, index) - window.scrollY) <= 1) {
        return null;
    }
    upper = startOf(geometry, index);
    if (pairHeight(geometry, index) <= pairHeight(geometry, lineWith(geometry, highest))) {
        travel(standUpper);
        return window.scrollY;
    }
    highest = upper;
    carried = false;
    standAnew();
    return window.scrollY;
}

/** The notes scrolled: the upper line is the one the musician sees now, while the music does not choose it. */
export function fallScrolled(): void {
    const geometry = state.geometry;
    if (shape !== null && held === null && geometry !== null && geometry.systems.length > 0 && (!heard.playing || handHolds())) {
        upper = startOf(geometry, inSight(geometry));
    }
}

/** The app is told in the next frame what the lanes show: nothing of their own while the cursor is in sight (`away`: page-playheads.ts has the one rule), else the upper line. */
export function reportFall(away: boolean): void {
    cursorAway = away;
    if (shape !== null && held === null) {
        cancelAnimationFrame(telling);
        telling = requestAnimationFrame(tellFall);
    }
}

function tellFall(): void {
    if (shape === null || held !== null || state.geometry === null) {
        return;
    }
    tell(heard.playing || !cursorAway ? null : upper);
}

function tell(tick: number | null): void {
    if (tick !== told) {
        told = tick;
        post({ fall: { tick } });
    }
}

/** The smallest share of the width the sheet may have (the kit's measure). */
function least(): number {
    return Number.parseFloat(token("polka-measure-lane-sheet-least")) || 1;
}

/** The line with the bar at `tick`, or the one before it where it is the last. */
function lineWith(geometry: ScoreGeometry, tick: number): number {
    return pairFrom(geometry, geometry.barAt(tick)?.system ?? 0);
}

function pairFrom(geometry: ScoreGeometry, index: number): number {
    return Math.max(0, Math.min(index, geometry.systems.length - 2));
}

function startOf(geometry: ScoreGeometry, index: number): number {
    return Math.min(...geometry.systems[index].bars.map((bar) => geometry.bars[bar].tick));
}

/** The upper line of those in view. */
function inSight(geometry: ScoreGeometry): number {
    const pages = pagesOfView();
    const [top, bottom] = [window.scrollY, window.scrollY + roomInView()];
    const of = geometry.systems.flatMap((system, index) => (pages === undefined || (system.page >= pages.first && system.page <= pages.last) ? [index] : []));
    const inView = of.filter((index) => geometry.systems[index].bottom > top && geometry.systems[index].top < bottom);
    const shown = inView.length > 0 ? inView : of;
    const cursor = geometry.barAt(cursorPlace()?.bar ?? NaN)?.system ?? -1;
    const boxes = shown.map((index) => lineBox(geometry, index));
    return pairFrom(geometry, shown[upperLine(boxes, shown.indexOf(cursor), top, bottom, lineSlack() * 2)] ?? 0);
}

function topOf(geometry: ScoreGeometry, index: number): number {
    return Math.max(0, lineBox(geometry, index).top - lineSlack());
}

/** How high line `index` and the next are as they stand over the panel: as they lie on one page, or, each on its own, with the room between two lines of a page. */
function pairHeight(geometry: ScoreGeometry, index: number): number {
    const [one, next] = [geometry.systems[index], geometry.systems[index + 1]];
    const first = lineBox(geometry, index);
    if (next === undefined) {
        return first.bottom - first.top + lineSlack();
    }
    const second = lineBox(geometry, index + 1);
    if (one.page === next.page || shape !== null) {
        return second.bottom - first.top + lineSlack();
    }
    const top = Math.min(...next.bars.map((bar) => geometry.bars[bar].ink.top));
    return geometry.lineInkBottom(index) - first.top + between(standingPages()) * pageWidth() + second.bottom - top + lineSlack();
}

function pageWidth(): number {
    return document.querySelector("#pages > .page")?.getBoundingClientRect().width || window.innerWidth;
}

function measured(geometry: ScoreGeometry): FallLines {
    const width = pageWidth();
    const boxes = geometry.systems.map((_, index) => lineBox(geometry, index));
    return {
        line: (Math.max(...boxes.map((box) => box.bottom - box.top)) + lineSlack()) / width,
        edge: Math.max(0, ...boxes.slice(1).map((_, index) => pairHeight(geometry, index) - underEdge(geometry, index + 1, boxes[index + 1]))) / width,
        two: pairHeight(geometry, lineWith(geometry, highest)) / width,
        highest: Math.max(...boxes.map((_, index) => pairHeight(geometry, pairFrom(geometry, index)))) / width,
    };
}

/** How much of line `index` with its `box` is under its upper stave: all but its edge. */
function underEdge(geometry: ScoreGeometry, index: number, box: { bottom: number }): number {
    return box.bottom + lineSlack() - Math.min(...geometry.systems[index].bars.map((bar) => geometry.bars[bar].staves[0]?.bottom ?? box.bottom));
}

/** What is engraved on a page, from its first line to its last, as shares of its width. */
function inkOf(page: PageGeometry): { top: number; bottom: number } {
    return { top: Math.min(...page.bars.map((bar) => bar.ink.top)) / page.width, bottom: Math.max(...page.bars.map((bar) => bar.ink.bottom)) / page.width };
}

/** The least room between two lines of a page, as a share of its width; 0 where no page has two. */
function between(pages: readonly PageGeometry[]): number {
    const rooms = pages.flatMap((page) => page.systems.slice(1).map((_, index) => {
        const [over, under] = [index, index + 1].map((line) => page.bars.filter((bar) => bar.system === line));
        return (Math.min(...under.map((bar) => bar.ink.top)) - Math.max(...over.map((bar) => bar.ink.bottom))) / page.width;
    }));
    return rooms.length === 0 ? 0 : Math.max(0, Math.min(...rooms));
}

/** How far each page goes up over the blank foot of the one before, for the lines of both to lie as on one page. */
function overlaps(pages: readonly PageGeometry[]): number[] {
    const room = between(pages);
    return pages.map((page, index) => {
        const before = pages[index - 1];
        if (before === undefined || before.bars.length === 0 || page.bars.length === 0) {
            return 0;
        }
        return Math.max(0, before.height / before.width - inkOf(before).bottom + inkOf(page).top - room);
    });
}
