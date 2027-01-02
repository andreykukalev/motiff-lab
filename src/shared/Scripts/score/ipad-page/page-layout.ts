// The pages of the iPad's score page: Verovio's A4 pages shown, where each bar sits read by the score geometry
// (Scripts/score/score-geometry.ts), every mark placed again whenever the pages move, and which pages are in view told to
// Swift (`pages`).
import { type PageGeometry, readPage } from "../page-reader.js";
import { ScoreGeometry } from "../score-geometry.js";
import { ScoreTimeline } from "../score-timeline.js";
import { type BarFrame, framesByTick } from "../pencil-marks.js";
import type { LaidOut, PageCommands, PagesInView } from "../page-contract.js";
import { markPageShape } from "../page-shape.js";
import { READING_LINE_PX, post, state } from "./page-state.js";
import { redraw } from "./page-ink.js";
import { placePhrases } from "./page-phrases.js";
import { placeNotes } from "./page-marks.js";
import { tintUnheard } from "./page-versions.js";
import { forgetRings, placeRings } from "./page-rings.js";
import { placeHeadPick } from "./page-head-marks.js";
import { placeSignFrame } from "./page-signs.js";
import { markPicked, keepTuplets, selection } from "./page-selection.js";
import { drawHeads, reportPlace, reportPlayheadAway } from "./page-playheads.js";
import { placeCount, showTopSystem } from "./page-count.js";
import { forgetSounding } from "./page-sounding.js";
import { forgetMark, tellMarkMoved } from "./page-mark-place.js";
import { drawClosed } from "./page-closed.js";
import { drawDiffers } from "./page-differs.js";
import { openRooms } from "./page-rooms.js";
import { forgetSignRooms, signsNeedRoom } from "./page-sign-room.js";
import { placeAsked } from "./page-asked.js";
import { placeTrace } from "./page-trace.js";
import { placeTries } from "./page-tries.js";
import { keepView, turningPages } from "./page-turning.js";
import { atEnd } from "./page-ends.js";
import { forgetGone, keepTop, laidOut, newRoom, noteTop } from "./page-top.js";
import { moveLines, otherPages, pagesCame } from "./page-lines-motion.js";
import { ownMove } from "./page-lines-wait.js";
import { stopMoving } from "./page-motion.js";
import { hideAhead } from "./page-ahead.js";
import { releaseFoot } from "./page-foot.js";
import { forgetSheet, reportSheet } from "./page-sheet-view.js";
import { drawPlaceOffer } from "./page-place-offer.js";
import { forgetGoneTo } from "./page-gone-to.js";
import { coverCut } from "./page-cut-line.js";
import { fallPage, fallScrolled, fallStands, forgetFallLines, refitFallSheet, sizeFallSheet } from "./page-fall-sheet.js";

/** What each engraved page holds, read when it is shown. */
let engraved: PageGeometry[] = [];
/** The same as they stand now, the pages of a PDF not read among their systems (page-unread.ts). */
let standing: PageGeometry[] = [];

/**
 * Shows the pages and reads where their bars are; `timemap` is Verovio's, with measures and rests. The pages take the shape
 * Verovio gave them (score.css `--page-ratio`: A4's, or that of the sheet the piece's lines need, Platform/PieceSheet.swift).
 * `moves`: what was seen before stays over them until `arriveLines` (page-lines-motion.ts).
 */
export function show({ pages, timemap, moves = false }: Parameters<PageCommands["show"]>[0]): LaidOut {
    otherPages(moves);
    reported = "";
    forgetSheet();
    forgetRings();
    forgetSignRooms();
    forgetFallLines();
    forgetGone();
    // Other pages: no card shows at a mark of the ones before (r-1), and no half of a page of before over them (a new
    // layout on other lines, the notes corrected; E-score-23), not even for the frame before the view is told again.
    forgetMark();
    hideAhead();
    releaseFoot();
    forgetSounding();
    const host = document.getElementById("pages") as HTMLElement;
    host.innerHTML = pages.map((svg, index) => `<div class="page" data-page="${index + 1}">${svg}</div>`).join("");
    state.svgs = pages;
    engraved = pages.map((svg, index) => readPage(svg, index + 1));
    standing = engraved;
    markPageShape(host, engraved);
    state.timeline = ScoreTimeline.fromTimemap(timemap);
    keepTuplets();
    tintUnheard();
    // Closed notes stay closed on pages engraved again (a turn of the iPad, «Вид страницы»), with no frame of them shown.
    drawClosed();
    const laid = layout();
    pagesCame();
    return laid;
}

/** What each engraved page shown holds (their shape: page-shape.ts). */
export function engravedPages(): readonly PageGeometry[] {
    return engraved;
}

/** What each page shown holds as its systems stand now. */
export function standingPages(): readonly PageGeometry[] {
    return standing;
}

/**
 * Where every bar sits now, in the document's pixels: after showing the pages and whenever the width changes. Tells Swift
 * so (`laid`), whether or not other pages are in view.
 */
export function layout(): LaidOut {
    forgetGoneTo();
    sizeFallSheet();
    stand();
    if (refitFallSheet()) {
        stand();
    }
    // The signs by hand need other room between the systems than they had (another width, other pages): once more, with it.
    if (signsNeedRoom()) {
        stand();
    }
    drawPlaceOffer();
    placeNotes();
    drawDiffers();
    placeTrace();
    placeAsked();
    placeTries();
    placeRings();
    placeHeadPick();
    placeSignFrame();
    markPicked();
    selection.place();
    // The playheads go where their places are on the pages now, as the band does (v0.6.3, #608 item 3).
    if (state.heads !== null) {
        reportPlace(drawHeads());
    }
    coverCut();
    reportPages();
    reportSheet();
    post({ laid: true });
    return { bars: state.frames.length, space: state.frames[0]?.space ?? 0 };
}

/** Signs by hand were drawn, changed or shown again by a command: where they need other room between the systems, the pages are laid out with it and the notes in view kept where they are. */
export function roomForSigns(): void {
    if (signsNeedRoom()) {
        layoutInView();
    }
}

/** The pages laid out with other room between their systems, the notes in view kept where they are and the rest going to its place. */
export function layoutInView(): void {
    moveLines(() => {
        const bringBack = keepTop(true);
        layout();
        bringBack();
    });
}

/** The systems with their rooms, where every bar then sits, and the signs over them. */
function stand(): void {
    standing = openRooms(engraved);
    const placements: { left: number; top: number; scale: number }[] = [];
    document.querySelectorAll("#pages > .page > svg").forEach((svg, index) => {
        const page = standing[index];
        if (page === undefined) {
            return;
        }
        // The page's view box is fitted into the element and centred, as preserveAspectRatio has it.
        const box = svg.getBoundingClientRect();
        const scale = Math.min(box.width / page.width, box.height / page.height);
        placements.push({
            left: box.left + window.scrollX + (box.width - page.width * scale) / 2,
            top: box.top + window.scrollY + (box.height - page.height * scale) / 2,
            scale,
        });
    });
    const timeline = state.timeline;
    const geometry = new ScoreGeometry(standing, placements, (id) => timeline?.measureOnset(id));
    state.geometry = geometry;
    state.frames = geometry.barFrames();
    state.byTick = framesByTick(state.frames);
    laidOut();
    redraw();
    placeCount();
    // And the marks at noteheads, the bar before the place and the round's chords, whose words keep clear of them and the count.
    placePhrases();
}

/**
 * The pages under the reading line: { first, last, count }, "p. 2 of 4" or, with two to a row, "pp. 1–2 of 4". Between
 * two rows the next row down is the one being read. Only the pages across the screen count: «По страницам» lays them in
 * one row, the view in the room and the rest beside it (page-turning.ts).
 */
export function inView(): PagesInView {
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")];
    if (pages.length === 0) {
        return { first: 0, last: 0, count: 0 };
    }
    // Over the falling notes the pages lie one over another's blank foot: the one of the upper line is read.
    const fall = fallStands() ? fallPage() : undefined;
    if (fall !== undefined) {
        return { first: fall, last: fall, count: pages.length };
    }
    const across = turningPages() ? pages.filter((page) => {
        const box = page.getBoundingClientRect();
        return box.right > 1 && box.left < window.innerWidth - 1;
    }) : pages;
    let shown = across.filter((page) => {
        const box = page.getBoundingClientRect();
        return box.top <= READING_LINE_PX && box.bottom > READING_LINE_PX;
    });
    if (shown.length === 0) {
        const next = across.find((page) => page.getBoundingClientRect().top > READING_LINE_PX) ?? across[across.length - 1] ?? pages[pages.length - 1];
        const top = next.getBoundingClientRect().top;
        shown = across.filter((page) => Math.abs(page.getBoundingClientRect().top - top) < 2);
    }
    const numbers = shown.map((page) => Number(page.dataset.page));
    return { first: Math.min(...numbers), last: Math.max(...numbers), count: pages.length };
}

/** Where each bar is now, in the document's pixels: what VoiceOver's bars and the shelf's lines are read from. */
export function frames(): BarFrame[] {
    return state.frames;
}

let reported = "";

/** Tells Swift which pages the bar names and whether they end the piece, when that changes. */
function reportPages(): void {
    const pages = inView();
    const end = atEnd(pages);
    const key = `${pages.first}-${pages.last}-${pages.count}-${end}`;
    if (key !== reported) {
        reported = key;
        post({ pages: { ...pages, end } });
    }
}

/** How high the drawer over the bottom of the screen is, in pixels, as `inset` was last told: 0 for none. */
let covered = 0;

/** The room between the top of the view and what covers its foot, in pixels: what a turn within a page scrolls by. */
export function roomInView(): number {
    return Math.max(0, window.innerHeight - covered);
}

/**
 * Room under the last page for a drawer over the bottom of the screen, in pixels, so the end of the piece can be read.
 * While the pages turn, a drawer that comes, goes or changes height gives the view a new room: it shows whole, with no
 * half of the next page laid for the room before (E-score-23, r-1).
 */
export function inset({ bottom }: Parameters<PageCommands["inset"]>[0]): LaidOut {
    const before = covered;
    covered = Math.max(0, bottom);
    document.body.style.paddingBottom = bottom > 0 ? `calc(var(--pad-bottom) + ${bottom}px)` : "";
    const laid = layout();
    if (covered !== before) {
        keepView();
    }
    return laid;
}

/** Listens to the page's scroll: the pages in view and whether the cursor is out of sight go to Swift, the selection's menu follows its band and a card its mark. */
export function listenScroll(): void {
    let scrolling = 0;
    window.addEventListener("scroll", () => {
        noteTop();
        cancelAnimationFrame(scrolling);
        scrolling = requestAnimationFrame(() => {
            fallScrolled();
            reportPages();
            reportSheet();
            reportPlayheadAway();
            showTopSystem();
            selection.placeMenu();
            tellMarkMoved(true);
        });
    }, { passive: true });
}

/**
 * Listens to the window's size: the pages and their marks are laid out again, the view turned to stays in
 * view with its first system the first (a turn of the iPad, Split View, a panel beside the notes), and a card follows its
 * mark. `resize` comes only after a frame with the pages in their new size and none of this done (#1387: a staff flashed as a
 * panel opened), so a new room is seen by an element of its size (score.css `.room`), before that frame is painted.
 */
export function listenResize(): void {
    let resizing = 0;
    let done = false;
    const relay = (): void => {
        cancelAnimationFrame(resizing);
        stopMoving();
        releaseFoot();
        ownMove(() => {
            const bringBack = keepTop();
            layout();
            bringBack();
        });
        tellMarkMoved(false);
    };
    window.addEventListener("resize", () => {
        cancelAnimationFrame(resizing);
        resizing = done ? 0 : requestAnimationFrame(relay);
        done = false;
    });
    const room = document.createElement("div");
    room.className = "room";
    document.body.append(room);
    new ResizeObserver(() => {
        if (newRoom()) {
            relay();
            done = true;
        }
    }).observe(room);
}
