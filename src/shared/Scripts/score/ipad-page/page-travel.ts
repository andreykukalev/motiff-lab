// The sheet goes to another place of the same notes (a page turned, the next page's top half, a place gone to; behavior.md, part 10,
// «Движение»; which way and how far: ../sheet-travel.ts). The view is there at once, so the sound, the next touch and whoever
// measures the pages wait for nothing; over it pass pictures of what was seen and of what is, the cursor on them led by the sound.
// Turned again on the way, the film goes on from where it is (E-motion-1). And one view of the notes shows through another (`dissolve`).
// One motion at a time, the page's (page-motion.ts).
import { type Band, apart, bandOf, between, passes, type Point, type Room, type Sheet, sheetFor, type Standing, stepOf } from "../sheet-travel.js";
import { coverCut } from "./page-cut-line.js";
import { cursorBefore, leadCursor } from "./page-lines-cursor.js";
import { sheetBefore } from "./page-lines-seen.js";
import { endAsViewGoes, freeze, mayMove, motionOf, nowMoving, overNotes, stopMoving } from "./page-motion.js";
import { writingNow } from "./page-row-rest.js";
import { pagesOfView, zoomed } from "./page-turning.js";

/** A picture of the view: it covers the screen, and the cursor on it goes on until `end`. */
interface Picture {
    element: HTMLElement;
    end: () => void;
}

/** The film over one part of the screen: its pictures, the one it goes to, where it left from. */
interface Film {
    band: Band;
    strip: HTMLElement;
    pictures: Map<Sheet, Picture>;
    to: Sheet;
    from: Point;
    motion: Animation;
}

/** The films on their way and what they lie on; null while none are. */
let passing: { cover: HTMLElement; films: Film[]; lookNoMore: () => void } | null = null;

const room = (): Room => ({ width: window.innerWidth, height: window.innerHeight });

function standing(): Standing {
    const half = document.getElementById("ahead")?.getBoundingClientRect().bottom ?? null;
    return { view: pagesOfView()?.first ?? 0, top: window.scrollY, half };
}

const keyOf = ({ view, top, half }: Standing): string => `${view} ${Math.round(top)} ${half !== null}`;

/** Whether the notes change at once: nothing moves them now, there are none, or the pen writes and its stroke is to be seen as it lifts (E-stylus-24, E-motion-2). */
function atOnce(): boolean {
    return !mayMove() || zoomed() || writingNow() || document.querySelector("#pages > .page") === null;
}

function layer(name: string): HTMLElement {
    const element = document.createElement("div");
    element.className = name;
    return element;
}

/** What the pictures lie on: over the notes, on the screen, wherever the view goes under it. */
function coverScreen(): HTMLElement {
    const cover = overNotes();
    cover.classList.add("travel");
    Object.assign(cover.style, { left: "0", top: "0" });
    document.body.append(cover);
    return cover;
}

/** What is seen now, copied. */
function picture(): Picture {
    const element = layer("sheet");
    sheetBefore(element, false);
    const cursor = cursorBefore(null);
    const drawing = leadCursor(cursor, () => null);
    element.append(...(cursor === null ? [] : [cursor.element]));
    return { element, end: () => { cancelAnimationFrame(drawing.frame); } };
}

/** `change` brings the view elsewhere in the same notes, at once, and the sheet is seen going there. */
export function travel(change: () => void): void {
    if (atOnce()) {
        stopMoving();
        change();
        return;
    }
    const [was, seen] = [standing(), picture()];
    change();
    const now = standing();
    const step = stepOf(was, now, room());
    if (step === null) {
        seen.end();
        return;
    }
    // The paper over a system the foot cuts was for where the view stood.
    coverCut();
    const band = bandOf(was, now, room());
    const film = passing?.films.find((each) => each.band.top === band.top && each.band.bottom === band.bottom && each.to.key === keyOf(was));
    if (film !== undefined) {
        seen.end();
        film.from = whereIs(film);
        film.motion.cancel();
        goOn(film, now, step);
        return;
    }
    if (passing === null || !passing.films.every((each) => apart(each.band, band))) {
        const before = freeze();
        seen.element.append(...(before === null ? [] : [before]));
        const cover = coverScreen();
        passing = { cover, films: [], lookNoMore: () => {} };
    }
    goOn(filmOf(band, seen, keyOf(was)), now, step);
}

/** A film with one picture on it, over `band` of the screen. */
function filmOf(band: Band, seen: Picture, key: string): Omit<Film, "motion"> {
    const window = layer("band");
    Object.assign(window.style, { top: `${band.top}px`, height: `${band.bottom - band.top}px` });
    const strip = layer("strip");
    strip.style.top = `${-band.top}px`;
    window.append(strip);
    passing?.cover.append(window);
    strip.append(seen.element);
    const to = { key, at: { x: 0, y: 0 }, run: 0 };
    return { band, strip, pictures: new Map([[to, seen]]), to, from: to.at };
}

/** Where the film is now. */
function whereIs({ from, to, motion }: Film): Point {
    return between(from, to.at, motion.effect?.getComputedTiming().progress ?? 1);
}

/** The film goes, from where it is, to what the view shows `now`. */
function goOn(film: Omit<Film, "motion">, now: Standing, step: Point): void {
    const on = passing;
    if (on === null) {
        return;
    }
    const to = sheetFor([...film.pictures.keys()], film.to, keyOf(now), step, room());
    if (!film.pictures.has(to)) {
        const seen = picture();
        Object.assign(seen.element.style, { left: `${to.at.x}px`, top: `${to.at.y}px` });
        film.strip.append(seen.element);
        film.pictures.set(to, seen);
    }
    for (const [sheet, seen] of film.pictures) {
        if (!passes(sheet, film.from, to.at, room())) {
            seen.end();
            seen.element.remove();
            film.pictures.delete(sheet);
        }
    }
    const at = ({ x, y }: Point): string => `translate(${-x}px, ${-y}px)`;
    const motion = film.strip.animate([{ transform: at(film.from) }, { transform: at(to.at) }], { ...motionOf("panel"), fill: "both" });
    const going: Film = Object.assign(film, { to, motion });
    on.films = [going, ...on.films.filter((each) => each !== going)];
    // The newest film ends the motion: it is the last to come.
    on.lookNoMore();
    const mine = { cover: on.cover, films: on.films, lookNoMore: endAsViewGoes() };
    passing = mine;
    nowMoving(on.cover, mine.films.map((each) => each.motion), () => {
        // Told also as these films go on (`nowMoving`): then others pass.
        if (passing === mine) {
            passing = null;
            mine.lookNoMore();
            mine.films.forEach((each) => { each.pictures.forEach((seen) => { seen.end(); }); });
        }
    });
}

/** `change` shows the notes in another view; what was seen, on its way too, gives way to them in place. */
export function dissolve(change: () => void): void {
    if (atOnce()) {
        stopMoving();
        change();
        return;
    }
    const seen = picture();
    const before = freeze();
    seen.element.append(...(before === null ? [] : [before]));
    change();
    const cover = coverScreen();
    cover.append(seen.element);
    const motion = cover.animate([{ opacity: 1 }, { opacity: 0 }], { ...motionOf("panel"), fill: "both" });
    const lookNoMore = endAsViewGoes();
    nowMoving(cover, [motion], () => {
        lookNoMore();
        seen.end();
    });
}
