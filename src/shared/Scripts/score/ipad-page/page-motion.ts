// The notes go from one size to another as a whole, never laid out on the way (behavior.md, part 10, «Движение»): at once in
// their new room, and what the musician sees goes there. Where the app gives them the room (a panel beside them, the panels put
// away), it moves the whole view together with the panel, by where the page stood (`leave`) and stands (`arrive`; Swift's
// PolkaFrameMotion). In any other room a copy of what is in view goes over them, then away. The pages themselves never
// move, so whoever measures them meanwhile finds them where they are.
import { token } from "../../layout/tokens.js";
import type { PageCommands, PageMove } from "../page-contract.js";
import { inkCopy, pageCopy } from "./page-ahead.js";
import { fallPage } from "./page-fall-sheet.js";
import { keptPage } from "./page-kept-line.js";
import { inView } from "./page-layout.js";
import { zoomed } from "./page-turning.js";

/** Where a page (from 1) stood on the screen, in the view's pixels. */
export interface PageOnScreen {
    page: number;
    left: number;
    top: number;
    height: number;
}

/** Sizes nearer than this are one: nothing grows. */
const ALIKE = 0.01;
/** The app waits this many frames at most for another room: none came, and the notes stand as they did. */
const FRAMES_MOST = 15;

/** Where the page the app moves stood (null: none was in view), and the width and height of its room; null while the app moves nothing. */
let left: { from: PageOnScreen | null; width: number; height: number } | null = null;

const nextFrame = (): Promise<void> => new Promise((done) => requestAnimationFrame(() => done()));

/** The room the pages have now; a pinch does not change it. */
function roomNow(): { width: number; height: number } {
    return { width: document.documentElement.clientWidth, height: document.documentElement.clientHeight };
}

function boxOf(page: number): DOMRect | undefined {
    return document.querySelector(`#pages > .page[data-page="${page}"]`)?.getBoundingClientRect();
}

/** The app is about to give the notes another room and to move them there: notes where the page of the line over the falling notes, else the one worked on, else the first in view, stands. */
export function leave(): void {
    stopMoving();
    const page = fallPage() ?? keptPage() ?? inView().first;
    const box = zoomed() ? undefined : boxOf(page);
    left = { ...roomNow(), from: box === undefined ? null : { page, left: box.left, top: box.top, height: box.height } };
}

/**
 * Answers once the notes stand in the room given since `leave` and that frame is on the screen: how the page came there from
 * where it stood, a point (x, y) of the view gone to (x * scale + move.x, y * scale + move.y); null where no page was in view, or is
 * not now. `more`: the room changes once more for the same way (the view told for it), so where the page stood is kept.
 */
export async function arrive({ more }: Parameters<PageCommands["arrive"]>[0]): Promise<PageMove | null> {
    const way = left;
    if (way === null) {
        return null;
    }
    const same = (): boolean => roomNow().width === way.width && roomNow().height === way.height;
    for (let frame = 0; frame < FRAMES_MOST && same(); frame++) {
        await nextFrame();
    }
    // The pages are laid out in the frame that finds the room (page-layout.ts `listenResize`), which is drawn before the next.
    await nextFrame();
    if (!more && left === way) {
        left = null;
    }
    const box = way.from === null ? undefined : boxOf(way.from.page);
    if (way.from === null || box === undefined || box.height <= 0 || way.from.height <= 0 || box.right <= 0 || box.left >= window.innerWidth) {
        return null;
    }
    const scale = box.height / way.from.height;
    return { scale, x: box.left - way.from.left * scale, y: box.top - way.from.top * scale };
}
/** What is on its way over the notes, and what more goes with it; null for none. */
let moving: { copy: HTMLElement; motions: readonly Animation[]; gone: () => void } | null = null;

/** Whether the notes may be seen on their way: not with «Уменьшение движения», nor while the app moves them. */
export function mayMove(): boolean {
    return left === null && !matchMedia("(prefers-reduced-motion: reduce)").matches;
}

/** The pages came to stand where they do now from where `from` stood: shows them on the way. Nothing with «Уменьшение движения», nor while the app moves them. */
export function moveFrom(from: PageOnScreen): void {
    stopMoving();
    const now = boxOf(from.page);
    if (!mayMove() || now === undefined || now.height <= 0) {
        return;
    }
    const scale = from.height / now.height;
    if (Math.abs(scale - 1) < ALIKE) {
        return;
    }
    const move = { x: from.left - now.left * scale, y: from.top - now.top * scale };
    // Across, only what is in view once they are there: the page beside this one stands just out of sight, and smaller, on the
    // way to grow, would look in from the side.
    const seen = (box: DOMRect): boolean => box.right > 0 && box.left < window.innerWidth
        && [{ y: 0, scale: 1 }, { y: move.y, scale }].some(({ y, scale: by }) => box.bottom * by + y > 0 && box.top * by + y < window.innerHeight);
    const copy = overNotes();
    const sheet = document.createElement("div");
    sheet.append(...copies(seen));
    copy.append(sheet);
    document.body.append(copy);
    // The sheet holds the document's pixels; the way is of the view's.
    const at = (by: number, x: number, y: number): string => `translate(${x}px, ${y}px) scale(${by}) translate(${-window.scrollX}px, ${-window.scrollY}px)`;
    const motion = sheet.animate([{ transform: at(scale, move.x, move.y) }, { transform: at(1, 0, 0) }], { ...motionOf("panel"), fill: "both" });
    nowMoving(copy, [motion]);
}

/** An empty sheet as large as the screen, for what covers the notes meanwhile (score.css `#moving`). It is not a thing of its own to VoiceOver. */
export function overNotes(): HTMLElement {
    const copy = document.createElement("div");
    copy.id = "moving";
    copy.setAttribute("aria-hidden", "true");
    Object.assign(copy.style, { left: `${window.scrollX}px`, top: `${window.scrollY}px`, width: `${window.innerWidth}px`, height: `${window.innerHeight}px` });
    return copy;
}

/** `copy` covers the notes and `motions` move it: it goes with the first of them, or with whatever else ends the motion, which `gone` is told; so is that of what covered them until now. */
export function nowMoving(copy: HTMLElement, motions: readonly Animation[], gone: () => void = () => {}): void {
    // Those that go on with the new ones do not end them.
    moving?.motions.forEach((motion) => { motion.onfinish = null; });
    moving?.gone();
    moving = { copy, motions, gone };
    if (motions.length > 0) {
        motions[0].onfinish = stopMoving;
    }
}

/** The time and the curve of a motion of the kit (`motion`), for whatever moves on the page by itself. */
export function motionOf(name: "panel" | "reflow"): { duration: number; easing: string } {
    return { duration: Number.parseFloat(token(`polka-motion-${name}`)) || 0, easing: token(`polka-motion-${name}-easing`) || "linear" };
}

/** The copy goes, and the notes are seen as they stand. */
export function stopMoving(): void {
    const last = moving;
    moving = null;
    last?.motions.forEach((motion) => { motion.cancel(); });
    last?.copy.remove();
    last?.gone();
}

/** What is on its way ends once the view goes elsewhere than it stands now (a finger, a wheel, the music followed): the pictures are of another place. Answers how to look no more. */
export function endAsViewGoes(): () => void {
    const stands = { x: window.scrollX, y: window.scrollY };
    const scrolled = (): void => {
        if (Math.abs(window.scrollX - stands.x) > 1 || Math.abs(window.scrollY - stands.y) > 1) {
            stopMoving();
        }
    };
    window.addEventListener("scroll", scrolled, { passive: true });
    return () => { window.removeEventListener("scroll", scrolled); };
}

/** Whether something is on its way over the notes. */
export function isMoving(): boolean {
    return moving !== null;
}

/** What is on its way stops as it is seen now, and is taken off the notes, to be a part of another picture; null for none. */
export function freeze(): HTMLElement | null {
    const last = moving;
    if (last === null) {
        return null;
    }
    moving = null;
    last.motions.forEach((motion) => {
        motion.commitStyles();
        motion.cancel();
    });
    last.gone();
    last.copy.remove();
    last.copy.removeAttribute("id");
    last.copy.classList.add("moved");
    Object.assign(last.copy.style, { left: "0", top: "0" });
    return last.copy;
}

/** The marks drawn over the pages, each an element of its own. */
export function marksOver(): Element[] {
    return [...document.body.children].filter((mark) => !mark.matches("#pages, #ink, #ahead, #moving, script"));
}

/** Copies of the pages and of the marks on them that are `seen`, where they stand in the document. */
function copies(seen: (box: DOMRect) => boolean): Element[] {
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")].filter((page) => seen(page.getBoundingClientRect())).map((page) => {
        const box = page.getBoundingClientRect();
        const copy = pageCopy(page);
        Object.assign(copy.style, { position: "absolute", left: `${box.left + window.scrollX}px`, top: `${box.top + window.scrollY}px`, width: `${box.width}px`, height: `${box.height}px` });
        return copy;
    });
    const marks = marksOver().filter((mark) => seen(mark.getBoundingClientRect())).map((mark) => {
        const copy = mark.cloneNode(true) as Element;
        copy.removeAttribute("id");
        return copy;
    });
    return [...pages, ...inkCopy(), ...marks];
}

/** A finger on the notes finds them where they stand. */
export function listenMoving(): void {
    window.addEventListener("pointerdown", stopMoving, { capture: true, passive: true });
}
