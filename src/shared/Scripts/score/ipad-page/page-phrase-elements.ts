// The elements the phrases' signs are made of on the iPad's score page (page-phrases.ts, page-phrase-tool.ts): a sign's
// part, a touch target. Where they stand is the callers'.
import type { Rect } from "../page-reader.js";
import type { Reach } from "../phrase-signs.js";

/**
 * A sign made and on the page, not yet in its place: called, it reads the sign's size and what is printed on its
 * system (reads only, never a write), and answers what moves the sign there and names its touch target.
 */
export type Made = () => (() => void);

/** What measures the words' ink; made at the first sign that needs it. */
let measuring: CanvasRenderingContext2D | null = null;

/** A sign's part on the page, not read out: `kind` is its class beside `phrase-sign`. */
export function sign(kind: string, content: string, left = 0, top = 0): HTMLElement {
    const element = document.createElement("span");
    element.className = `phrase-sign ${kind}`;
    element.setAttribute("aria-hidden", "true");
    if (kind === "comma") {
        element.innerHTML = content;
    } else {
        element.textContent = content;
    }
    document.body.append(element);
    moveTo(element, left, top);
    return element;
}

/** From where to where the ink of a word on one line reaches in its box, from the box's top; a sign with no words (a flag) is its box; reads only. */
export function inkOf(element: HTMLElement): Reach {
    measuring ??= document.createElement("canvas").getContext("2d");
    if (measuring === null || element.textContent === "") {
        return { top: 0, bottom: element.offsetHeight };
    }
    measuring.font = getComputedStyle(element).font;
    const word = measuring.measureText(element.textContent ?? "");
    const line = (element.offsetHeight + word.fontBoundingBoxAscent - word.fontBoundingBoxDescent) / 2;
    return { top: line - word.actualBoundingBoxAscent, bottom: line + word.actualBoundingBoxDescent };
}

/** Puts an element at a point of the document. */
export function moveTo(element: HTMLElement, left: number, top: number): void {
    element.style.left = `${left}px`;
    element.style.top = `${top}px`;
}

/** Cuts a word by hand to `width`: it ends in «…» there (Web/score.css, `.cut`). */
export function cutTo(element: HTMLElement, width: number): void {
    element.classList.add("cut");
    element.style.width = `${width}px`;
}

/** A button over the page: `kind` is its class, `label` what a screen reader says of it. */
export function button(kind: string, box: Rect, label: string): HTMLButtonElement {
    const element = document.createElement("button");
    element.type = "button";
    element.className = kind;
    element.setAttribute("aria-label", label);
    moveTo(element, box.left, box.top);
    element.style.width = `${box.right - box.left}px`;
    element.style.height = `${box.bottom - box.top}px`;
    document.body.append(element);
    return element;
}
