// «Вся пьеса» on the iPad (PolkaWholePicture.swift): the lines of the pages shown, small in their columns
// (../whole-piece.ts), drawn as a picture by the score's page. Nothing of the page is laid out or drawn again.
import type { PageCommands } from "../page-contract.js";
import type { PageGeometry, Rect } from "../page-reader.js";
import { type LineInk, type WholeLine, wholePiece } from "../whole-piece.js";
import { closeIn } from "./page-closed.js";
import { engravedPages } from "./page-layout.js";
import { canvasOf, pageInk, painted, pngOf } from "./page-pictures.js";
import { state } from "./page-state.js";

/** The most pixels WebKit on an iPad gives a canvas, and the most all the pages take while they are drawn; a longer piece has fewer to a point. */
const MOST_PIXELS = 16_000_000;

/** The picture at `scale` pixels to a point, in the page's ink with nothing under the notes, the notes closed on the page left out. Rejects where it cannot be drawn. */
export async function wholePicture({ scale, ...sheet }: Parameters<PageCommands["wholePicture"]>[0]): ReturnType<PageCommands["wholePicture"]> {
    const pages = engravedPages();
    const { timeline, svgs } = state;
    if (timeline === null || pages.length === 0 || !(sheet.page > 0 && sheet.columns >= 1 && scale > 0)) {
        throw new Error("no pages to show whole");
    }
    const fine = Math.min(scale, Math.sqrt(MOST_PIXELS / pages.reduce((all, page) => all + sheet.page ** 2 * page.height / page.width, 0)));
    // Words measured before their font has come are of another height.
    await document.fonts.ready;
    const copies = svgs.map((svg) => new DOMParser().parseFromString(svg, "image/svg+xml").documentElement);
    const boxes = lineBoxes(copies, pages);
    const small = await paintedPages(copies, pages, sheet.page * fine);
    // Hidden notes hold their room: the lines stand as with them.
    const { lines, ...piece } = wholePiece(pages, timeline, (bar) => {
        const at = pages.findIndex((page) => page.number === bar.page);
        const { box, numbers } = boxes[at].get(bar.id) ?? { box: bar, numbers: [] };
        return { box: inked(small[at], box, small[at].width / pages[at].width), numbers };
    }, sheet);
    if (!(piece.width > 0 && piece.height > 0)) {
        throw new Error("a piece with no size");
    }
    const shown = closeIn(copies) ? await paintedPages(copies, pages, sheet.page * fine) : small;
    const dense = Math.min(scale, Math.sqrt(MOST_PIXELS / (piece.width * piece.height)));
    const { canvas, context } = canvasOf(Math.round(piece.width * dense), Math.round(piece.height * dense));
    lines.forEach((line) => drawLine(context, shown[pages.findIndex((page) => page.number === line.page)], line, fine, dense));
    return { ...piece, picture: pngOf(canvas) };
}

/** Each page drawn `width` pixels wide. */
async function paintedPages(copies: readonly Element[], pages: readonly PageGeometry[], width: number): Promise<HTMLCanvasElement[]> {
    const small: HTMLCanvasElement[] = [];
    for (const [index, page] of pages.entries()) {
        small.push(await painted(new XMLSerializer().serializeToString(copies[index]), Math.round(width), Math.round(width * page.height / page.width), pageInk()));
    }
    return small;
}

/** The box of the line each bar that begins one is on and of its numbers, by the bar's id, page by page in the page's units, read while `copies` of the pages stand unseen in the document. */
function lineBoxes(copies: readonly Element[], pages: readonly PageGeometry[]): Map<string, LineInk>[] {
    const host = document.createElement("div");
    host.style.cssText = "position: fixed; left: 0; top: 0; width: 1000px; visibility: hidden";
    host.append(...copies);
    document.body.append(host);
    const boxes = copies.map((copy, index) => {
        const whole = copy.getBoundingClientRect();
        const unit = pages[index].width / whole.width;
        const boxOf = (drawn: Element): Rect => {
            const box = drawn.getBoundingClientRect();
            return { left: (box.left - whole.left) * unit, top: (box.top - whole.top) * unit, right: (box.right - whole.left) * unit, bottom: (box.bottom - whole.top) * unit };
        };
        return new Map([...copy.querySelectorAll("g.system")].map((system) => {
            const numbers = [...system.querySelectorAll("g.mNum text, g.voltaBracket text")].map(boxOf);
            return [system.querySelector("g.measure")?.id ?? "", { box: boxOf(system), numbers }];
        }));
    });
    host.remove();
    return boxes;
}

/** A line's `box` without the empty paper over and under its ink on its page `small`: a word's box is as high as its font's tallest sign. */
function inked(small: HTMLCanvasElement, box: Rect, scale: number): Rect {
    const [left, top] = [Math.max(0, Math.floor(box.left * scale)), Math.max(0, Math.floor(box.top * scale))];
    const [width, height] = [Math.ceil(box.right * scale) - left, Math.min(small.height, Math.ceil(box.bottom * scale)) - top];
    const { data } = (small.getContext("2d") as CanvasRenderingContext2D).getImageData(left, top, width, height);
    const empty = (row: number): boolean => {
        for (let alpha = row * width * 4 + 3; alpha < (row + 1) * width * 4; alpha += 4) {
            if (data[alpha] > 0) {
                return false;
            }
        }
        return true;
    };
    let [first, end] = [0, height];
    while (first < end && empty(first)) {
        first++;
    }
    while (end > first && empty(end - 1)) {
        end--;
    }
    return first === end ? box : { ...box, top: (top + first) / scale, bottom: (top + end) / scale };
}

/** A line taken from its page `small`, drawn at `scale` pixels to a point, to where it stands in the picture at `dense`. */
function drawLine(context: CanvasRenderingContext2D, small: HTMLCanvasElement, { from, left, top }: WholeLine, scale: number, dense: number): void {
    const [x, y] = [Math.round(from.left * scale), Math.round(from.top * scale)];
    const [width, height] = [Math.round(from.right * scale) - x, Math.round(from.bottom * scale) - y];
    const shrunk = dense / scale;
    context.drawImage(small, x, y, width, height, Math.round(left * dense), Math.round(top * dense), Math.round(width * shrunk), Math.round(height * shrunk));
}
