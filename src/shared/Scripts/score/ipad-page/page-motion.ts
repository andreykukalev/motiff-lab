// The notes grow or shrink together with the panel beside them (kit rules, «Боковая панель и страница»: 220 ms with the panel):
// they are laid out at once in their new room, and a copy of what is in view goes over them from the size they had to the
// size they have, then away. The pages themselves never move, so whoever measures them meanwhile finds them where they are.
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { inkCopy, pageCopy } from "./page-ahead.js";

/** Where a page (from 1) stood on the screen, in the view's pixels. */
export interface PageOnScreen {
    page: number;
    left: number;
    top: number;
    height: number;
}

/** Sizes nearer than this are one: nothing grows. */
const ALIKE = 0.01;
/** The copy on its way; null for none. */
let moving: { copy: HTMLElement; motion: Animation } | null = null;

/** The pages came to stand where they do now from where `from` stood: shows them on the way. Nothing with «Уменьшение движения». */
export function moveFrom(from: PageOnScreen): void {
    stopMoving();
    const now = document.querySelector(`#pages > .page[data-page="${from.page}"]`)?.getBoundingClientRect();
    // «Ноты крупно» hides the notes: nobody sees them move.
    if (state.focus || now === undefined || now.height <= 0 || matchMedia("(prefers-reduced-motion: reduce)").matches) {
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
    const copy = document.createElement("div");
    copy.id = "moving";
    copy.setAttribute("aria-hidden", "true");
    Object.assign(copy.style, { left: `${window.scrollX}px`, top: `${window.scrollY}px`, width: `${window.innerWidth}px`, height: `${window.innerHeight}px` });
    const sheet = document.createElement("div");
    sheet.append(...copies(seen));
    copy.append(sheet);
    document.body.append(copy);
    // The sheet holds the document's pixels; the way is of the view's.
    const at = (by: number, x: number, y: number): string => `translate(${x}px, ${y}px) scale(${by}) translate(${-window.scrollX}px, ${-window.scrollY}px)`;
    const motion = sheet.animate([{ transform: at(scale, move.x, move.y) }, { transform: at(1, 0, 0) }], { duration: Number.parseFloat(token("t-base")) || 0, easing: "ease-in-out", fill: "both" });
    moving = { copy, motion };
    motion.onfinish = stopMoving;
}

/** The copy goes, and the notes are seen as they stand. */
export function stopMoving(): void {
    moving?.motion.cancel();
    moving?.copy.remove();
    moving = null;
}

/** Copies of the pages and of the marks on them that are `seen`, where they stand in the document. */
function copies(seen: (box: DOMRect) => boolean): Element[] {
    const pages = [...document.querySelectorAll<HTMLElement>("#pages > .page")].filter((page) => seen(page.getBoundingClientRect())).map((page) => {
        const box = page.getBoundingClientRect();
        const copy = pageCopy(page);
        Object.assign(copy.style, { position: "absolute", left: `${box.left + window.scrollX}px`, top: `${box.top + window.scrollY}px`, width: `${box.width}px`, height: `${box.height}px` });
        return copy;
    });
    const marks = [...document.body.children].filter((mark) => !mark.matches("#pages, #ink, #ahead, script") && seen(mark.getBoundingClientRect())).map((mark) => {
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
