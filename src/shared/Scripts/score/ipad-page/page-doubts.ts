// The bars whose notes a PDF's reading is unsure of (kit rules, «PDF: все состояния», «Ноты из PDF»; canvas PD-18): a
// dashed frame round the bar and its number on a plate over the frame's corner, clear of the notes; a tap on the number
// opens the PDF there. They lie over the pages and engrave nothing, and are placed again whenever the pages are laid out
// or a phrase's or a label's sign, which the numbers keep clear of, is drawn. The pages not read are page-unread.ts's.
import type { Rect } from "../page-reader.js";
import type { PageCommands } from "../page-contract.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import type { PageDoubt } from "../page-tool-marks.js";
import { clearSpot } from "../lead-label.js";
import { setBox } from "../selection-boxes.js";
import { token } from "../../layout/tokens.js";
import { boxesOf, printedOn, roomRound } from "./page-phrase-places.js";
import { layout } from "./page-layout.js";
import { post, state } from "./page-state.js";
import { keepTop } from "./page-top.js";
import { setUnread } from "./page-unread.js";

const FRAME_CLASS = "check-frame";
const NUMBER_CLASS = "check-flag";
/** What the musician has over the bars: a bar's number gives way to it. */
const SIGNS = "body > .phrase-sign:is(.number, .letter, .name), body > .label-sign, body > .lead-bar-label";

let doubtful: readonly PageDoubt[] = [];
let unread = "[]";

/**
 * The bars read with doubts and the pages not read; none of either draws none. Pages not read that change are given their
 * room, the notes in view kept where they are. Answers how many bars are framed.
 */
export function checks(given: Parameters<PageCommands["checks"]>[0]): number {
    doubtful = given.doubtful ?? [];
    const places = JSON.stringify(given.unread ?? []);
    if (places !== unread) {
        unread = places;
        setUnread(given.unread ?? []);
        const bringBack = keepTop(true);
        layout();
        bringBack();
    } else {
        drawDoubts();
    }
    return document.querySelectorAll(`body > .${FRAME_CLASS}`).length;
}

/** Draws the frames and the numbers where their bars are now; none in focus. */
export function drawDoubts(): void {
    for (const old of document.querySelectorAll(`body > :is(.${FRAME_CLASS}, .${NUMBER_CLASS})`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null || state.focus || doubtful.length === 0) {
        return;
    }
    const numbers = doubtful.flatMap((doubt) => {
        const bar = geometry.barAt(doubt.tick);
        if (bar === undefined) {
            return [];
        }
        const round = Number.parseFloat(token("polka-space-sm")) || 0;
        const box = { left: bar.left, right: bar.right, top: Math.min(bar.top, bar.ink.top) - round, bottom: Math.max(bar.bottom, bar.ink.bottom) + round };
        const frame = document.createElement("div");
        frame.className = FRAME_CLASS;
        frame.setAttribute("aria-hidden", "true");
        setBox(frame, box);
        const number = numberOf(doubt);
        document.body.append(frame, number);
        return [{ number, box, bar }];
    });
    placeNumbers(geometry, numbers);
}

/** A bar's number on its plate: a button where the PDF can open at it. */
function numberOf({ bar, label }: PageDoubt): HTMLElement {
    const number = document.createElement(label === undefined ? "span" : "button");
    number.className = NUMBER_CLASS;
    number.textContent = `${bar}.`;
    if (label !== undefined) {
        number.dataset.bar = String(bar);
        number.setAttribute("aria-label", label);
    }
    return number;
}

/**
 * Each number over its frame's left corner, its foot no lower than the notes begin; at the right corner or higher, by the
 * shorter way, where something is printed or written there.
 */
function placeNumbers(geometry: ScoreGeometry, numbers: readonly { number: HTMLElement; box: Rect; bar: ScoreBar }[]): void {
    const inset = Number.parseFloat(token("polka-measure-pdf-doubt-number-inset")) || 0;
    const signs = boxesOf(document.querySelectorAll(SIGNS));
    const printed = new Map<number, Rect[]>();
    const spots = numbers.map(({ number, box, bar }) => {
        const [width, height] = [number.offsetWidth, number.offsetHeight];
        const [left, top] = [box.left + inset, box.top + inset - height];
        const room = { width, height, clear: Number.parseFloat(token("polka-space-2xs")) || 0, ceiling: roomRound(geometry, bar, printed).ceiling, floor: Infinity };
        const around = [...printedOn(bar, printed), ...signs];
        const clear = [left, box.right - inset - width].flatMap((at) => clearSpot(room, at, top, around, -1)).sort((one, other) => one.moved - other.moved);
        return clear[0] ?? { left, top };
    });
    numbers.forEach(({ number }, index) => {
        number.style.left = `${spots[index].left}px`;
        number.style.top = `${spots[index].top}px`;
    });
}

/** A tap on a bar's number names the bar to Swift, which opens the PDF there; false for a tap on anything else. */
export function tapOnDoubt(target: Element | null): boolean {
    const number = target?.closest<HTMLElement>(`button.${NUMBER_CLASS}`) ?? null;
    if (number === null) {
        return false;
    }
    post({ checkFlag: Number(number.dataset.bar) });
    return true;
}
