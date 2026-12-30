// The notes come on other lines («Тактов в строке», the notes engraved again), or the lines come to lie elsewhere (labels over
// them), and go there from where the musician saw them (behavior.md, part 10, «Что куда движется»; which piece goes where:
// ../lines-motion.ts). The notes are laid out once: `leave` keeps what is seen over them (page-lines-seen.ts), they change
// under it, `arriveLines` brings the line worked on to its height (page-kept-line.ts `standLine`) and moves pieces of the
// two pictures: each that both have goes straight, the old picture of it on the new one, which takes over on the way; what
// changed its line fades where it was and comes where it is, before and after the others are on their way. The cursor goes
// with its bar, by the sound. One motion at a time, the page's (page-motion.ts): a finger, a turn or another change ends it.
import type { PageCommands } from "../page-contract.js";
import type { Rect } from "../page-reader.js";
import { carried, comesFrom, comesTo, onTheWay, sameLines, type Slice, slicesOf, standStill } from "../lines-motion.js";
import { anchorOf, type ViewAnchor } from "../view-anchor.js";
import { state } from "./page-state.js";
import { roomInView } from "./page-layout.js";
import { keptLine, type KeptLine, standLine } from "./page-kept-line.js";
import { lineStarts, linesSeen, pictureOf, type Sheet, sheetBefore, sheetNow, type ShownLine } from "./page-lines-seen.js";
import { motionOf, nowMoving, overNotes, stopMoving } from "./page-motion.js";
import { lineAt, placeAt, standAt } from "./page-navigation.js";
import { movedMeanwhile, ownMove, waitHere, waitNoMore } from "./page-lines-wait.js";
import { cursorBefore, cursorOn, type CursorPlace, leadCursor, type SeenCursor } from "./page-lines-cursor.js";
import { cursorTick } from "./page-playheads.js";
import { keepView, turningPages, zoomed } from "./page-turning.js";
import { writingNow } from "./page-row-rest.js";

/** What changed its line fades over the first of the way, comes over the last, and in between the old picture of a piece gives way to the new (behavior.md, part 10). */
const GONE_BY = 0.35;
const COMES_FROM = 0.6;
const HALF_WAY = (GONE_BY + COMES_FROM) / 2;
/** The app is to say `arriveLines` within this long, in ms; without it the notes are seen as they are, and come to their place without a motion. */
const KEPT_MOST_MS = 2000;

/** What was seen before the change, over the notes meanwhile. */
interface Before {
    cover: HTMLElement;
    old: HTMLElement;
    cursor: SeenCursor | null;
    sheet: Sheet;
    lines: ShownLine[];
    /** Where a piece of those lines is seen: on its way, if they were moving. */
    from: (slice: Slice) => Rect;
    /** They were moving. */
    turned: boolean;
    /** These go on: the pictures of them on their way before are not left behind. */
    goOn: (keys: ReadonlySet<Slice["keys"][number]>) => void;
}

/** What of the lines is remembered as they are left: which bar's is kept, or the place at the view's top, what the lines began at and what was seen. */
interface Left {
    kept: KeptLine | null;
    place: ViewAnchor | null;
    starts: number[];
    before: Before | null;
}

/** The lines left for other pages; null while none are. */
let left: Left | null = null;
/** The motion under way: its pieces with their pictures, the lines they go to and how far it is; null for none. */
let under: { going: readonly Going[]; lines: readonly ShownLine[]; share: () => number; cursor: () => CursorPlace | null } | null = null;
/** The pages shown have all their marks: from then on a change of their room is the musician's. */
let whole = false;

/** «Уменьшение движения»: the notes change at once. */
function lessMotion(): boolean {
    return matchMedia("(prefers-reduced-motion: reduce)").matches;
}

/** Whether the lines are on their way, or left and not there yet, behind what was seen before. */
export function linesMove(): boolean {
    return under !== null || left?.before?.cover.isConnected === true;
}

/** Other pages come: `moves`, from what the musician sees now to the same piece on its new lines; else at once, and until they have their marks nothing moves. */
export function otherPages(moves: boolean): void {
    if (moves && !zoomed()) {
        // Changes one after another leave from the first, unless the musician went elsewhere since.
        left = left === null || movedMeanwhile() ? leave(true) : left;
    } else {
        left = null;
        stopMoving();
    }
    whole = false;
}

/** The other pages are laid out and wait for their marks, where a scroll on its way or fewer pages leave the view. */
export function pagesCame(): void {
    if (left === null) {
        waitNoMore();
        return;
    }
    window.scrollTo({ left: window.scrollX, top: window.scrollY, behavior: "instant" });
    keepView();
    waitHere();
}

/** `lay` lays the pages shown out with their lines elsewhere, the line worked on where it is, and they go there; `arriveLines` moves those that wait for it. */
export function moveLines(lay: () => void): void {
    const mine = left === null && whole && !zoomed() && !lessMotion() ? leave(false) : null;
    ownMove(lay);
    if (mine !== null) {
        goFrom(mine.before, mine.kept?.bar ?? null, mine.starts);
    }
}

function leave(replaced: boolean): Left {
    return { kept: keptLine(window.scrollY, roomInView()), place: placeAt({ y: window.scrollY }), starts: lineStarts(), before: seenBefore(replaced) };
}

/**
 * The pages shown have all their marks: the notes stand with the line worked on at its height, or, where neither the place
 * nor the cursor was in view, at `place`, else as they stood, and go there; where the musician moved them meanwhile, they
 * stay (E-lines-28). False where they did not leave (a page just opened, or zoomed in), and the app brings the place back
 * itself.
 */
export function arriveLines(place: Parameters<PageCommands["arriveLines"]>[0]): boolean {
    whole = true;
    const mine = left;
    left = null;
    if (mine === null) {
        return false;
    }
    const stays = movedMeanwhile() || zoomed();
    waitNoMore();
    if (stays) {
        stopMoving();
        return true;
    }
    const at = anchorOf(place) ?? mine.place;
    if (mine.kept === null || !standLine(mine.kept, sameLines(mine.starts, lineStarts()))) {
        standBy(at);
    }
    goFrom(mine.before, mine.kept?.bar ?? at?.key ?? null, mine.starts);
    return true;
}

function standBy(place: ViewAnchor | null): void {
    if (turningPages()) {
        standAt(place);
        return;
    }
    const line = lineAt(place);
    if (line !== null) {
        window.scrollTo({ top: line, behavior: "instant" });
    }
}

/** What is seen now, kept over the notes: their pages and marks, or, where they were on their way, that picture as it stands. Null, and the notes change at once, while the pen writes: its stroke is to be seen as it lifts (E-stylus-24). */
function seenBefore(replaced: boolean): Before | null {
    const geometry = state.geometry;
    if (geometry === null || writingNow()) {
        stopMoving();
        return null;
    }
    const was = under;
    const share = was?.share() ?? 1;
    const lines = linesSeen(geometry, sheetNow());
    const cursor = cursorBefore(was?.cursor() ?? null);
    const cover = overNotes();
    cover.classList.add("lines");
    Object.assign(cover.style, { left: "0", top: "0" });
    const old = layer("old");
    const kept = layer("kept");
    const running = document.getElementById("moving");
    if (was !== null && running !== null) {
        running.getAnimations({ subtree: true }).forEach((motion) => {
            motion.commitStyles();
            motion.cancel();
        });
        // What had come of the notes shows through the paper over them, as it stood.
        old.append(kept, ...[...running.children].filter((part) => !part.matches(".ph-black")));
    } else {
        old.append(kept);
    }
    cover.append(old, ...(cursor === null ? [] : [cursor.element]));
    const sheet = sheetBefore(kept, replaced);
    stopMoving();
    document.body.append(cover);
    const late = setTimeout(stopMoving, KEPT_MOST_MS);
    // The musician goes elsewhere: the notes are seen there.
    const scrolled = (): void => {
        if (movedMeanwhile()) {
            stopMoving();
        }
    };
    window.addEventListener("scroll", scrolled, { passive: true });
    const drawing = leadCursor(cursor, () => null);
    nowMoving(cover, [], () => {
        clearTimeout(late);
        window.removeEventListener("scroll", scrolled);
        cancelAnimationFrame(drawing.frame);
    });
    const goOn: Before["goOn"] = (keys) => {
        was?.going.filter(({ slice }) => slice.keys.every((key) => keys.has(key))).forEach((piece) => { piece.was.remove(); piece.now.remove(); });
    };
    const before = { cover, old, cursor, sheet, turned: was !== null, goOn };
    if (was === null) {
        return { ...before, lines, from: (slice) => slice.was };
    }
    // Only what was on its way goes on from there: the rest had gone or not come yet.
    const wayOf = (line: ShownLine, key: Slice["keys"][number]): Slice | undefined => was.going.find(({ slice }) => slice.keys.includes(key) && was.lines[slice.lines.now].starts === line.starts)?.slice;
    return {
        ...before,
        lines: lines.map((line) => ({ ...line, cells: line.cells.map((cell) => (wayOf(line, cell.key) === undefined ? { ...cell, right: cell.left } : cell)) })),
        from: (slice) => {
            const line = lines[slice.lines.was];
            const [first, last] = [wayOf(line, slice.keys[0]), wayOf(line, slice.keys[slice.keys.length - 1])];
            const begin = first === undefined ? slice.was : onTheWay(slice.was, first, share);
            return { ...begin, right: last === undefined ? slice.was.right : onTheWay(slice.was, last, share).right };
        },
    };
}

function layer(name: string): HTMLElement {
    const element = document.createElement("div");
    element.className = name;
    return element;
}

/** Moves the notes from what was seen `before` to where they stand now, the line with the bar at `anchor` over every other; `starts`: what the lines began at. */
function goFrom(before: Before | null, anchor: number | null, starts: readonly number[]): void {
    const geometry = state.geometry;
    if (before === null || !before.cover.isConnected || geometry === null || lessMotion()) {
        if (before !== null) {
            stopMoving();
        }
        return;
    }
    const sheet = sheetNow();
    const lines = linesSeen(geometry, sheet);
    const same = sameLines(starts, lineStarts());
    const slices = slicesOf(before.lines, lines, anchor, { left: 0, top: 0, right: window.innerWidth, bottom: window.innerHeight });
    if (same && !before.turned && standStill(slices)) {
        stopMoving();
        return;
    }
    const way = { ...motionOf(same ? "panel" : "reflow"), fill: "both" } as const;
    const going = slices.map((slice) => ({
        slice, from: before.from(slice), was: pictureOf(before.sheet, before.lines[slice.lines.was], slice.was), now: pictureOf(sheet, lines[slice.lines.now], slice.now),
    }));
    before.goOn(new Set(slices.flatMap((slice) => slice.keys)));
    const motions = play(before, going, way);
    const share = (): number => motions[0].effect?.getComputedTiming().progress ?? 0;
    const cursor = before.cursor;
    const bar = geometry.barAt(cursorTick())?.tick;
    const goes = cursor !== null && bar !== undefined && slices.some((slice) => slice.keys.includes(bar));
    if (cursor !== null && !goes) {
        before.old.append(cursor.element);
    }
    const stands = { x: window.scrollX, y: window.scrollY };
    // The view went elsewhere (a turn, the music followed): the pictures are of another place.
    const scrolled = (): void => {
        if (Math.abs(window.scrollX - stands.x) > 1 || Math.abs(window.scrollY - stands.y) > 1) {
            stopMoving();
        }
    };
    window.addEventListener("scroll", scrolled, { passive: true });
    const drawing = leadCursor(goes ? cursor : null, share);
    under = { going, lines, share, cursor: () => (goes && cursor !== null ? cursorOn(cursor, share()) : null) };
    nowMoving(before.cover, motions, () => {
        window.removeEventListener("scroll", scrolled);
        cancelAnimationFrame(drawing.frame);
        under = null;
    });
}

/** A piece on its way: the pictures of it, from where the old one is seen. */
interface Going {
    slice: Slice;
    from: Rect;
    was: HTMLElement;
    now: HTMLElement;
}

/** Puts the pictures in their layers and starts them: under all the paper, which clears where the new notes come, then the old picture fading, then the pieces both have. */
function play(before: Before, going: readonly Going[], way: KeyframeAnimationOptions): Animation[] {
    const paper = layer("paper whole");
    const cover = before.cover;
    cover.prepend(paper, ...going.map(({ slice }) => place(layer("paper"), slice.now)));
    before.old.append(...going.map(({ from }) => place(layer("paper"), from)));
    for (const { was, now } of going) {
        cover.append(now, was);
    }
    if (before.cursor !== null) {
        cover.append(before.cursor.element);
    }
    return [
        paper.animate([{ opacity: 1 }, { opacity: 1, offset: COMES_FROM }, { opacity: 0 }], way),
        before.old.animate([{ opacity: 1 }, { opacity: 0, offset: GONE_BY }, { opacity: 0 }], way),
        ...going.flatMap(({ slice, from, was, now }) => [
            was.animate([{ transform: asSeen(slice.was, from) }, { transform: asSeen(slice.was, comesTo(slice)) }], way),
            was.animate([{ opacity: 1 }, { opacity: 1, offset: HALF_WAY }, { opacity: 0, offset: COMES_FROM }, { opacity: 0 }], way),
            now.animate([{ transform: asSeen(slice.now, carried(comesFrom(slice), slice.was, from)) }, { transform: "none" }], way),
            now.animate([{ opacity: 0 }, { opacity: 0, offset: GONE_BY }, { opacity: 1, offset: HALF_WAY }, { opacity: 1 }], way),
        ]),
    ];
}

function place(element: HTMLElement, box: Rect): HTMLElement {
    Object.assign(element.style, { left: `${box.left}px`, top: `${box.top}px`, width: `${box.right - box.left}px`, height: `${box.bottom - box.top}px` });
    return element;
}

/** The transform that shows what stands at `box` at `seen`, from its corner. */
function asSeen(box: Rect, seen: Rect): string {
    const [across, down] = [(seen.right - seen.left) / (box.right - box.left), (seen.bottom - seen.top) / (box.bottom - box.top)];
    return `translate(${seen.left - box.left}px, ${seen.top - box.top}px) scale(${across}, ${down})`;
}
