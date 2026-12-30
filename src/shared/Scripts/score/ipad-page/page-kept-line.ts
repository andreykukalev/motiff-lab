// The line the musician works on, which keeps its height on the screen as the notes get another room (page-top.ts; behavior.md,
// «Боковая панель»; #1351): the system with the chosen place, else with the cursor, where one is in view. A page made smaller
// begins above that height, so clean paper is held over the pages (the margin over `#pages`) until the room is another again
// or, on a page taller than the room, until it is turned.
import type { ViewAnchor } from "../view-anchor.js";
import type { ScoreBar, ScoreGeometry, ScoreSystem } from "../score-geometry.js";
import type { PageOnScreen } from "./page-motion.js";
import { state } from "./page-state.js";
import { layout, roomInView } from "./page-layout.js";
import { cursorPlace } from "./page-playheads.js";
import { chosenPlace } from "./page-selection.js";
import { holdView } from "./page-foot.js";
import { keepView, pagesOfView, showView, turningPages } from "./page-turning.js";
import { lineAround, lineSlack } from "./page-whole-line.js";

/** The line kept: the start of its system, for the place it has once laid out again, and where that was on the screen and on its page. */
export interface KeptLine {
    place: ViewAnchor;
    /** The bar worked on, by its tick: the place's first on that system, or the cursor's. On other lines it is its line that is kept. */
    bar: number;
    /** How far its staves' top is from the view's top, in pixels. */
    at: number;
    page: number;
    /** How far down its page it starts, and how high it is, as shares of the page's height. */
    down: number;
    high: number;
    /** How far down its page the last system ends, as a share too. */
    foot: number;
}

/** Where the pages stood down the document when they were laid out: by then the room is another, their boxes are too. */
let boxes: PageBox[] = [];
/** How much clean paper is over the pages, in pixels. */
let over = 0;

interface PageBox {
    left: number;
    top: number;
    height: number;
}

function pageBoxes(): PageBox[] {
    return [...document.querySelectorAll("#pages > .page")].map((page) => {
        const { left, top, height } = page.getBoundingClientRect();
        return { left: left + window.scrollX, top: top + window.scrollY, height };
    });
}

/** The pages were laid out: where they stand is noted. */
export function noteBoxes(): void {
    boxes = pageBoxes();
}

/** Where `page`, else the first page in view, stood on the screen as the pages were laid out last, the view at `left` and `top`. */
export function stoodAt(page: number | undefined, left: number, top: number): PageOnScreen | null {
    const first = page ?? pagesOfView()?.first ?? boxes.findIndex((box) => box.top + box.height > top) + 1;
    const box = boxes[first - 1];
    return box === undefined ? null : { page: first, left: box.left - left, top: box.top - top, height: box.height };
}

/** The line to keep, of a view that began at `top` and was `height` high; null where neither the place nor the cursor was in it. */
export function keptLine(top: number, height: number): KeptLine | null {
    const geometry = state.geometry;
    if (geometry === null) {
        return null;
    }
    const pages = pagesOfView();
    const bar = [...placeBars(geometry), geometry.barAt(cursorPlace()?.bar ?? NaN)].find((each) => {
        const system = geometry.systems[each?.system ?? -1];
        return system !== undefined && system.bottom > top && system.top < top + height
            && (pages === undefined || (system.page >= pages.first && system.page <= pages.last));
    });
    return bar === undefined ? null : lineOfBar(geometry, bar, geometry.systems[bar.system].top - top);
}

/** The line that holds `bar`, to be kept `at` from the view's top, where the pages were laid out last. */
function lineOfBar(geometry: ScoreGeometry, bar: ScoreBar, at: number): KeptLine | null {
    const system = geometry.systems[bar.system];
    const box = boxes[system.page - 1];
    if (box === undefined || box.height <= 0) {
        return null;
    }
    const key = Math.min(...system.bars.map((each) => geometry.bars[each].tick));
    return {
        place: { key, fraction: 0 }, bar: bar.tick, at, page: system.page,
        foot: (Math.max(...geometry.systems.flatMap((other, index) => other.page === system.page ? [geometry.lineInkBottom(index)] : [])) - box.top) / box.height,
        down: (system.top - box.top) / box.height, high: (system.bottom - system.top) / box.height,
    };
}

/** The page with the line kept, of the view as it stands; undefined where neither the place nor the cursor is in it. */
export function keptPage(): number | undefined {
    return keptLine(window.scrollY, roomInView())?.page;
}

/** The bars of the chosen place, the first first. */
function placeBars(geometry: ScoreGeometry): ScoreBar[] {
    const place = chosenPlace();
    return place === null ? [] : geometry.bars.filter((bar) => bar.end > place.start && bar.tick < place.end);
}

/** The system that holds the bar at `tick` as the notes stand now. */
function systemWith(tick: number): ScoreSystem | undefined {
    const geometry = state.geometry;
    return geometry?.systems[geometry.barAt(tick)?.system ?? -1];
}

/**
 * The notes came on other lines: the one that holds the bar of `kept` now comes to the height that line stood at, with clean
 * paper over the pages or room under them where they end too soon. A line that began over the view's top stands whole under it
 * on other lines (not the `same`): smaller now, it could be out of sight at that height (E-lines-29). False where the notes
 * have no such bar.
 */
export function standLine(kept: KeptLine, same: boolean): boolean {
    const page = systemWith(kept.bar)?.page;
    const shown = pagesOfView();
    if (page === undefined) {
        return false;
    }
    if (shown !== undefined && (page < shown.first || page > shown.last)) {
        showView(page);
    }
    const geometry = state.geometry;
    const bar = geometry?.barAt(kept.bar);
    const before = over;
    const height = same || kept.at >= 0 || bar === undefined ? kept.at : bar.top - lineAround(bar, bar.page).top;
    const { at, whole } = holdOver(!geometry || bar === undefined ? null : lineOfBar(geometry, bar, height));
    if (over !== before) {
        layout();
    }
    const to = whole ? 0 : Math.max(0, (systemWith(kept.bar)?.top ?? 0) - at);
    holdView(to);
    keepView(to);
    return true;
}

/**
 * Lays as much clean paper over the pages, not laid out again yet, as `line` needs to stand at its height in the room they
 * have now; none with no line. Answers that height, less where the system would not stand whole over the room's foot, and
 * whether its page is whole in the room, which then stands still.
 */
export function holdOver(line: KeptLine | null): { at: number; whole: boolean } {
    setOver(0);
    const box = line === null ? undefined : pageBoxes()[line.page - 1];
    if (line === null || box === undefined) {
        return { at: 0, whole: false };
    }
    const room = roomInView();
    const at = Math.min(line.at, room - line.high * box.height - lineSlack());
    const whole = turningPages() && box.height <= room;
    const needed = at - (box.top + line.down * box.height);
    // All the systems of a page whole in the room stay in it.
    setOver(Math.max(0, whole ? Math.min(needed, room - lineSlack() - box.top - line.foot * box.height) : needed));
    return { at, whole };
}

/** Whether a page of those that turn is whole in the room. */
export function wholeInRoom(page: number): boolean {
    return turningPages() && (pageBoxes()[page - 1]?.height ?? 0) <= roomInView();
}

/** The clean paper over the pages goes, before they are laid out again. */
export function releaseOver(): void {
    setOver(0);
}

/** The clean paper over the pages goes and they are laid out again, if there was any; answers where `top`, told with it, is without it. */
export function layOutWithoutOver(top: number): number {
    const held = over;
    if (held === 0) {
        return top;
    }
    releaseOver();
    layout();
    return Math.max(0, top - held);
}

/** How much clean paper is held over the pages, in pixels. */
export function heldOver(): number {
    return over;
}

/** Holds clean paper so high over the pages, before they are laid out again. */
export function setOver(height: number): void {
    over = height;
    // On the pages' own element: a custom property would style every sign of the piece anew.
    document.getElementById("pages")?.style.setProperty("margin-top", `${height}px`);
}
