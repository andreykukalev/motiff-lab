// The stylus where it writes (canvas ST-01; design/polka/behavior.ru.md, 4.11.9): its touches are Swift's (InkInput), which the
// page never hears. One lifted where it came down leaves a dot, but on a sign it presses the sign, as a finger does: Swift
// asks here (`pressSign`).
import { token } from "../../layout/tokens.js";
import type { PageCommands, PagePoint } from "../page-contract.js";
import { tapOnMark } from "./page-taps.js";

/** The signs the stylus presses: a phrase's number, a part's letter, a label's words, a note's sign and a bookmark's title. */
const SIGNS = "body > .phrase-sign:is(.number, .letter), body > .label-sign, body > .marker, body > .bmb > .w";

/**
 * The stylus lifted where it came down, in the document's pixels: on a sign, or within the kit's 24 by 24 round it, the sign
 * is pressed as by a finger. Answers whether one was.
 */
export function pressSign({ x, y }: Parameters<PageCommands["pressSign"]>[0]): boolean {
    const view = document.body.getBoundingClientRect();
    const at = { x: x + view.left - document.body.scrollLeft, y: y + view.top - document.body.scrollTop };
    // The kit's size is the screen's, whatever the zoom.
    const least = (Number.parseFloat(token("polka-measure-stylus-sign")) || 0) / (window.visualViewport?.scale ?? 1);
    const sign = [...document.querySelectorAll(SIGNS)].find((shown) => isOn(shown.getBoundingClientRect(), at, least));
    return sign !== undefined && tapOnMark(buttonOf(sign));
}

/** Whether a point is on a box, taken `least` wide and high about its middle where it is smaller; on none that does not show. */
function isOn(box: DOMRect, at: PagePoint, least: number): boolean {
    return box.width > 0 && Math.abs(at.x - middle(box).x) <= Math.max(box.width, least) / 2
        && Math.abs(at.y - middle(box).y) <= Math.max(box.height, least) / 2;
}

/**
 * What a press of the sign acts on: a phrase's number and letter (page-phrases.ts `drawTargets`) and a label's words
 * (page-labels.ts) have their button over them.
 */
function buttonOf(sign: Element): Element {
    const buttons = sign.matches(".phrase-sign") ? "body > button.phrase-mark" : sign.matches(".label-sign") ? "body > button.label-mark" : null;
    if (buttons === null) {
        return sign;
    }
    const at = middle(sign.getBoundingClientRect());
    return [...document.querySelectorAll(buttons)].find((button) => isOn(button.getBoundingClientRect(), at, 0)) ?? sign;
}

function middle(box: DOMRect): PagePoint {
    return { x: (box.left + box.right) / 2, y: (box.top + box.bottom) / 2 };
}
