// The elements the phrases' signs are made of on the iPad's score page (page-phrases.ts, page-phrase-tool.ts): a sign's
// part, a touch target. Where they stand is the callers'.
import type { Rect } from "../page-reader.js";

/**
 * A sign made and on the page, not yet in its place: called, it reads the sign's size and what is printed on its
 * system (reads only, never a write), and answers what moves the sign there and names its touch target.
 */
export type Made = () => (() => void);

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

/** Puts an element at a point of the document. */
export function moveTo(element: HTMLElement, left: number, top: number): void {
    element.style.left = `${left}px`;
    element.style.top = `${top}px`;
}

/** Puts an element over a box of the document. */
export function fitTo(element: HTMLElement, box: Rect): void {
    moveTo(element, box.left, box.top);
    element.style.width = `${box.right - box.left}px`;
    element.style.height = `${box.bottom - box.top}px`;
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
    fitTo(element, box);
    document.body.append(element);
    return element;
}
