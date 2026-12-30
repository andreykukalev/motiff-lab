// The pencil's marks on the iPad's score page (#479): strokes kept against their bars and drawn exactly as the web app
// did (Scripts/score/pencil-marks.ts). Swift draws the live stroke with the same outline and grain (InkInput.swift); when it
// ends, Swift hands its points here to be kept against its bar (`anchor`), saves the stroke through music-core
// (`ink.add`), and gives the marks back to be drawn (`draw`). The marks are filled with the grain of Web/grain.png
// (score.html, #479 item 7); the eraser takes what it passes over of the pencil's and the marker's marks alone, as it moves
// (`rub`; BUG-05, #1398), and Swift saves what it did when it lifts (`rubEnd`).
import { barsOfPage, movedIntoRoom, pageRooms } from "../mark-room.js";
import { NO_RUBBING, type Rubbing, rubAlong, rubbedMarks } from "../eraser.js";
import { type BarFrame, DEFAULT_WIDTH, HIGHLIGHTER_SIZES, PEN_SIZES, type PencilMark, anchorMark, outlinePath, placeMark } from "../pencil-marks.js";
import type { PageCommands, PagePoint } from "../page-contract.js";
import type { Rect } from "../page-reader.js";
import { state } from "./page-state.js";
import { ownReach } from "./page-foot.js";
import { boxesOf } from "./page-phrase-places.js";

const SVG = "http://www.w3.org/2000/svg";
/** A page that is not seen makes no picture, and what waits for one waits no longer than this, in ms. */
const PICTURED_MS = 100;

/** The piece's marks, as music-core answers them (`marks.ink`). */
let marks: PencilMark[] = [];
let nextId = 0;
/** The press of the eraser now (BUG-05): what it has cut since it came down. */
let rubbing: Rubbing = NO_RUBBING;
/** The pages' rooms (mark-room.ts) as they were measured with these bars, where the marks are shown in them, and those made since, which stand as made. */
let rooms = roomsIn([], []);
/** The paths made for the marks where they are shown (`placed`), so that a change draws only what it changed. */
const drawn = new WeakMap<object, SVGElement>();

/**
 * Keeps a stroke, its points in the document's pixels, against the bar it starts in, at the thickness chosen (0 to 2);
 * an empty object when there is no bar (WebKit's async calls do not take a null back).
 */
export function anchor({ points, tool, colour, width = DEFAULT_WIDTH }: Parameters<PageCommands["anchor"]>[0]): ReturnType<PageCommands["anchor"]> {
    const id = madeMarkId();
    // The thickness chosen in the palette, thin to thick, as the web app's pencil layer sizes its marks.
    const size = (tool === "highlighter" ? HIGHLIGHTER_SIZES : PEN_SIZES)[width] ?? (tool === "highlighter" ? HIGHLIGHTER_SIZES : PEN_SIZES)[DEFAULT_WIDTH];
    return anchorMark(framesAt(points[0]), points, { id, tool, colour, size }) ?? {};
}

/** An id for a mark made now, which `placed` leaves where it was made until the pages are laid out again. */
function madeMarkId(): string {
    nextId += 1;
    const id = `m${Date.now().toString(36)}${nextId.toString(36)}`;
    roomsNow().made.add(id);
    return id;
}

/**
 * The eraser moved on to these points, in the document's pixels, `reach` of them round each: what is under it goes at once, as
 * a real eraser leaves a line in pieces (BUG-05, #1398), and only what changed is drawn. Answers how many marks the page shows.
 */
export function rub({ points, reach }: Parameters<PageCommands["rub"]>[0]): number {
    const moved = rubAlong(rubbing, marks, points ?? [], { framesAt, place: placed, hold, reach, newId: madeMarkId });
    rubbing = moved.rubbing;
    const shown = rubbedMarks(rubbing, marks);
    if (moved.cut) {
        const paths = pathsOf(shown);
        const ink = document.getElementById("ink") as Element;
        ink.querySelectorAll("path").forEach((path) => {
            if (!paths.has(path)) {
                path.remove();
            }
        });
        paths.forEach((mark, path) => {
            if (!path.isConnected) {
                (mark.tool === "highlighter" ? ink.querySelector(".highlights") : ink)?.append(path);
            }
        });
    }
    return shown.length;
}

/**
 * The eraser lifted: what the press did, for Swift to save as one step: the saved marks it took, whole (for Undo), and the
 * pieces left of them, each kept against its bar. The page shows them gone until music-core's answer is drawn.
 */
export function rubEnd(): ReturnType<PageCommands["rubEnd"]> {
    const done = rubbing;
    rubbing = NO_RUBBING;
    marks = rubbedMarks(done, marks);
    return { removed: done.removed, added: done.pieces };
}

/**
 * Draws the piece's marks, as music-core answers them (`marks.ink`), all of them after each stroke: one that is as it was stays
 * the same mark here, and so keeps its path.
 */
export function draw(kept: Parameters<PageCommands["draw"]>[0]): number {
    const before = new Map(marks.map((mark) => [mark.id, mark]));
    marks = (kept.marks ?? []).map((mark) => {
        const own = before.get(mark.id);
        return own !== undefined && JSON.stringify(own) === JSON.stringify(mark) ? own : mark;
    });
    redraw();
    return marks.length;
}

/** The page's next picture is made, or, where it makes none (the app put away), a moment has gone. */
async function pictured(): Promise<void> {
    await new Promise<void>((done) => {
        requestAnimationFrame(() => { setTimeout(done); });
        setTimeout(done, PICTURED_MS);
    });
}

/**
 * Whether a mark kept is to be seen: drawn, with a size, and hidden by no rule of the page (E-stylus-24). Answers once it is in
 * the page's picture, for the line drawn live to give way to it with neither a gap nor a moment of both.
 */
export async function strokeShown({ id }: Parameters<PageCommands["strokeShown"]>[0]): Promise<boolean> {
    await pictured();
    const path = [...document.querySelectorAll<SVGElement>("#ink path")].find((one) => one.dataset.id === id);
    if (path === undefined) {
        return false;
    }
    const { width, height } = path.getBoundingClientRect();
    return width > 0 && height > 0 && getComputedStyle(path).visibility === "visible";
}

/** The marks kept at the bars of these pages, from 1, for «Стереть все рисунки на странице…» (#1135): each mark is its bar's, wherever it reaches. */
export function pagesInk({ first, last }: Parameters<PageCommands["pagesInk"]>[0]): ReturnType<PageCommands["pagesInk"]> {
    const here = new Set((state.geometry?.bars ?? []).filter(({ page }) => page >= first && page <= last).map((bar) => bar.tick));
    return { marks: marks.filter((mark) => here.has(mark.bar)) };
}

function roomsIn(frames: readonly BarFrame[], pages: Rect[]) {
    return { frames, pages, places: new WeakMap<PencilMark, ReturnType<typeof placeMark>>(), made: new Set<string>() };
}

/** The bars a stroke begun here may be kept against (mark-room.ts). */
function framesAt(start: PagePoint | undefined): readonly BarFrame[] {
    return start === undefined ? state.frames : barsOfPage(state.frames, start, roomsNow().pages);
}

/** The pages' rooms with the bars where they are now, measured once for a layout. */
function roomsNow(): typeof rooms {
    if (rooms.frames !== state.frames) {
        const whole = { left: 0, right: document.documentElement.scrollWidth, top: 0, bottom: ownReach() };
        rooms = roomsIn(state.frames, pageRooms(boxesOf(document.querySelectorAll("#pages > .page")), whole));
    }
    return rooms;
}

/**
 * Where a mark is shown: at its bar, moved into the room of the bar's page where its shape reaches past it (#1354); one made
 * since the pages were laid out does not leave the stylus that made it.
 */
function placed(mark: PencilMark): ReturnType<typeof placeMark> {
    const { pages, places, made } = roomsNow();
    let place = places.get(mark);
    if (place === undefined) {
        place = placeMark(mark, state.byTick);
        const bar = state.byTick.get(mark.bar);
        if (place !== null && bar !== undefined && !made.has(mark.id)) {
            const { x, y } = movedIntoRoom(place.points, bar, pages);
            place = { ...place, points: place.points.map((point) => ({ ...point, x: point.x + x, y: point.y + y })) };
        }
        places.set(mark, place);
    }
    return place;
}

/** A piece the eraser left stays exactly where it was cut until the pages are laid out again. */
function hold(piece: PencilMark, place: NonNullable<ReturnType<typeof placeMark>>): void {
    roomsNow().places.set(piece, place);
}

/** The marks' paths, each with its mark; one drawn before where its mark still stands is the same one, not made again. */
function pathsOf(shown: readonly PencilMark[]): Map<Element, PencilMark> {
    const paths = new Map<Element, PencilMark>();
    for (const mark of shown) {
        const place = placed(mark);
        if (place === null) {
            continue;
        }
        let path = drawn.get(place);
        if (path === undefined) {
            path = document.createElementNS(SVG, "path");
            path.setAttribute("class", `mark ${mark.tool} ${mark.colour}`);
            path.setAttribute("d", outlinePath(place.points, place.radius, mark.tool === "pen"));
            path.dataset.id = mark.id;
            drawn.set(place, path);
        }
        paths.set(path, mark);
    }
    return paths;
}

/** Draws the marks again over the pages where they are now. */
export function redraw(): void {
    const ink = document.getElementById("ink") as Element;
    // As large as the pages, not as the document it made before: it lies over them and would keep that size (a turn of
    // the iPad, «По страницам» laying the pages in a row), nor as the room held under them (page-foot.ts).
    ink.setAttribute("width", "0");
    ink.setAttribute("height", "0");
    ink.setAttribute("width", String(document.documentElement.scrollWidth));
    ink.setAttribute("height", String(ownReach()));
    const paths = [...pathsOf(rubbedMarks(rubbing, marks))];
    // The highlighter's strokes are one layer under the pencil's, opaque inside it and translucent as a whole, so where
    // strokes overlap the colour is as light as anywhere else (#479 item 9).
    const highlights = document.createElementNS(SVG, "g");
    highlights.setAttribute("class", "highlights");
    highlights.append(...paths.filter(([, mark]) => mark.tool === "highlighter").map(([path]) => path));
    ink.replaceChildren(highlights, ...paths.filter(([, mark]) => mark.tool !== "highlighter").map(([path]) => path));
}
