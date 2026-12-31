// The stylus where it writes (canvas ST-01; design/polka/behavior.ru.md, 4.11.9): its touches are Swift's (InkInput), which the
// page never hears. One lifted where it came down leaves a dot, but on a sign it presses the sign, as a finger does: Swift
// asks here (`pressSign`), where on the margin «назад» stands clear of the signs there (`freeSpot`), and which bar is under the tip (`barAt`).
import { token } from "../../layout/tokens.js";
import type { PageCommands, PagePoint, TickRange } from "../page-contract.js";
import { state, windowShift } from "./page-state.js";
import { tapOnFinger, tapOnMark } from "./page-taps.js";

/** The signs the stylus presses: a phrase's number, a part's letter, a place's name, a label's words, a note's sign and the two buttons of a try's plate. */
const SIGNS = "body > .phrase-sign:is(.number, .letter, .place), body > .label-sign, body > .marker, body > .try-plate > button";

/** The signs «назад» gives way to (ST-02). */
const MARGIN_SIGNS = "body > .marker";

/**
 * The stylus lifted where it came down, in the document's pixels: on a sign, or within the kit's 24 by 24 round it, the sign
 * is pressed as by a finger, and so is a notehead or its digit while «Пальцы» asks for one (E-fingers-26). Answers whether one was.
 */
export function pressSign(at: Parameters<PageCommands["pressSign"]>[0]): boolean {
    const sign = signUnder(at);
    return sign === undefined ? tapOnFinger(at, least() / 2) : tapOnMark(buttonOf(sign));
}

/** The touch target of the label whose words the stylus is on, a point of the document; null on none. */
export function labelUnder(at: PagePoint): HTMLElement | null {
    const sign = signUnder(at);
    return sign?.matches(".label-sign") === true ? buttonOf(sign) as HTMLElement : null;
}

/** The kit's least size of a sign to press, the screen's whatever the zoom. */
function least(): number {
    return (Number.parseFloat(token("polka-measure-stylus-sign")) || 0) / (window.visualViewport?.scale ?? 1);
}

function signUnder({ x, y }: PagePoint): Element | undefined {
    const by = windowShift();
    return [...document.querySelectorAll(SIGNS)].find((shown) => isOn(shown.getBoundingClientRect(), { x: x + by.x, y: y + by.y }, least()));
}

/** The first of the boxes that stands over no margin note's sign; the first when each does. */
export function freeSpot({ spots }: Parameters<PageCommands["freeSpot"]>[0]): number {
    const by = windowShift();
    const signs = [...document.querySelectorAll(MARGIN_SIGNS)].map((shown) => shown.getBoundingClientRect()).filter((box) => box.width > 0);
    const free = spots.findIndex((spot) => !signs.some((box) => box.left < spot.right + by.x && box.right > spot.left + by.x
        && box.top < spot.bottom + by.y && box.bottom > spot.top + by.y));
    return Math.max(free, 0);
}

/** The bar at a point of the document, else the nearest to it. */
export function barAt({ x, y }: PagePoint): TickRange | null {
    const bar = state.geometry?.barNear(x, y);
    return bar !== undefined && Number.isFinite(bar.end) ? { start: bar.tick, end: bar.end } : null;
}

/** Whether a point is on a box, taken `least` wide and high about its middle where it is smaller; on none that does not show. */
function isOn(box: DOMRect, at: PagePoint, least: number): boolean {
    return box.width > 0 && Math.abs(at.x - middle(box).x) <= Math.max(box.width, least) / 2
        && Math.abs(at.y - middle(box).y) <= Math.max(box.height, least) / 2;
}

/**
 * What a press of the sign acts on: a phrase's number and letter and a place's name (page-phrases.ts `drawTargets`) and a label's words
 * (page-labels.ts) have their button over them.
 */
function buttonOf(sign: Element): Element {
    const buttons = sign.matches(".phrase-sign") ? "body > button.phrase-mark, body > button.place-mark" : sign.matches(".label-sign") ? "body > button.label-mark" : null;
    if (buttons === null) {
        return sign;
    }
    const at = middle(sign.getBoundingClientRect());
    return [...document.querySelectorAll(buttons)].find((button) => isOn(button.getBoundingClientRect(), at, 0)) ?? sign;
}

function middle(box: DOMRect): PagePoint {
    return { x: (box.left + box.right) / 2, y: (box.top + box.bottom) / 2 };
}
