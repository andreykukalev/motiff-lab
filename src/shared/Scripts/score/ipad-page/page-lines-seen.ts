// What the musician sees of the lines on the iPad's score page, before and after the notes come on other lines, for
// page-lines-motion.ts: where every line in view and its bars stand on the screen (`linesSeen`), and a picture of a piece of a line
// (`pictureOf`), as if cut out of the paper: its bars, the signs of others that reach into it, the marks and the musician's
// strokes. Read from a `Sheet`: the pages shown, or those before them, taken off the page or copied (`sheetBefore`). Changes nothing of
// the pages but, with `sheetBefore`, takes them away.
import { type Cell, reachOfLines, type SeenLine, type Span } from "../lines-motion.js";
import type { Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { state } from "./page-state.js";
import { inkCopy } from "./page-ahead.js";
import { marksOver } from "./page-motion.js";
import { lineBox, lineSlack } from "./page-whole-line.js";

/** The notes as they stood at one moment: their pages, the marks and the strokes over them, and where the document's corner was on the screen. */
export interface Sheet {
    /** The pages in view, by their number from 1. */
    pages: ReadonlyMap<number, HTMLElement>;
    /** Each measure of those pages by its bar's id. */
    measures: ReadonlyMap<string, Element>;
    marks: readonly Element[];
    ink: SVGElement | null;
    corner: { x: number; y: number };
}

/** A line in view: how it moves (lines-motion.ts), its page, and its bars' ids. */
export interface ShownLine extends SeenLine {
    page: number;
    ids: readonly string[];
    /** From its highest note to its lowest beam, without the air that words and a phrase's number have over the notes. */
    ink: Span;
}

/** The signs a line begins with, drawn in its first bar. */
const SIGNS = ":scope > .staff > :is(.clef, .keySig, .meterSig)";
/** What Verovio prints on a page over and under its lines. */
const PRINTED = ["pgHead", "pgFoot"];
/** A mark may be drawn so far past its own box (the cursor's head, a ring at the place's edge). */
const MARK_REACH_PX = 24;

function meets(one: Rect, other: Rect, by = 0): boolean {
    return one.right + by > other.left && one.left - by < other.right && one.bottom + by > other.top && one.top - by < other.bottom;
}

function pagesInView(): Map<number, HTMLElement> {
    const view = { left: 0, top: 0, right: window.innerWidth, bottom: window.innerHeight };
    return new Map([...document.querySelectorAll<HTMLElement>("#pages > .page")].filter((page) => meets(page.getBoundingClientRect(), view, -1))
        .map((page) => [Number(page.dataset.page), page]));
}

function measuresOf(pages: Iterable<HTMLElement>): Map<string, Element> {
    return new Map([...pages].flatMap((page) => [...page.querySelectorAll("g.measure")]).map((measure) => [measure.id, measure]));
}

/** Which signs of the engraving the pages in view have and where: notes that differ in one differ here, the same ones engraved again do not. */
export function drawnInView(): string {
    return [...pagesInView().values()].flatMap((page) => [...page.querySelectorAll("use")])
        .map((sign) => `${sign.getAttribute("xlink:href")?.split("-")[0]} ${sign.getAttribute("transform")}`).join();
}

/** The notes as they are shown now, themselves. The cursor is in no picture: it moves by itself. */
export function sheetNow(): Sheet {
    const pages = pagesInView();
    const ink = document.getElementById("ink");
    return {
        pages, measures: measuresOf(pages.values()), marks: marksOver().filter((mark) => !mark.matches(".ph-black")),
        ink: ink instanceof SVGElement ? ink : null, corner: { x: -window.scrollX, y: -window.scrollY },
    };
}

/**
 * The notes as they are shown now, to keep on `host`, which covers the screen, while others come: the pages themselves where
 * those are `replaced`, else copies.
 */
export function sheetBefore(host: HTMLElement, replaced: boolean): Sheet {
    const now = sheetNow();
    const boxes = new Map([...now.pages].map(([number, page]) => [number, page.getBoundingClientRect()]));
    const pages = new Map([...now.pages].map(([number, page]) => [number, replaced ? page : page.cloneNode(true) as HTMLElement]));
    const measures = measuresOf(pages.values());
    const marks = now.marks.map((mark) => withoutIds(mark.cloneNode(true) as Element));
    const [ink = null] = now.ink === null ? [] : inkCopy();
    const over = document.createElement("div");
    over.className = "document";
    at(over, now.corner);
    over.append(...(ink === null ? [] : [ink]), ...marks);
    for (const [number, page] of pages) {
        stand(page, boxes.get(number) as DOMRect, { x: 0, y: 0 });
        withoutIds(page, replaced);
    }
    host.append(...pages.values(), over);
    const ahead = document.getElementById("ahead")?.cloneNode(true) as HTMLElement | undefined;
    if (ahead !== undefined) {
        ahead.classList.add("ahead");
        over.append(withoutIds(ahead));
    }
    return { pages, measures, marks, ink, corner: now.corner };
}

/**
 * No second element answers to an id of the pages shown (page-ahead.ts `pageCopy`), but the picture's own, by which Verovio
 * scopes its style, and, on pages taken off with the `glyphs` they draw, those of the glyphs.
 */
function withoutIds(copy: Element, glyphs = false): Element {
    if (!glyphs) {
        copy.querySelectorAll("style").forEach((style) => { style.remove(); });
    }
    for (const named of [copy, ...copy.querySelectorAll("[id]")]) {
        if (!named.matches(".page > svg") && !(glyphs && named.closest("defs") !== null)) {
            named.removeAttribute("id");
        }
    }
    return copy;
}

/** The document's corner put there, by no transform: a mark multiplies with the notes under it only in one layer with them. */
function at(over: HTMLElement, corner: { x: number; y: number }): void {
    Object.assign(over.style, { left: `${corner.x}px`, top: `${corner.y}px` });
}

/** `page`, or a part of it, where it stood on the screen, on what stands at `corner`. */
function stand(page: HTMLElement, box: Rect, corner: { x: number; y: number }): void {
    Object.assign(page.style, {
        position: "absolute", left: `${box.left - corner.x}px`, top: `${box.top - corner.y}px`, width: `${box.right - box.left}px`, height: `${box.bottom - box.top}px`,
    });
}

/** A line whose pieces are cut at whole pixels: a layer that moves by itself is drawn from one, half a pixel off the page otherwise. */
function wholePixels(line: ShownLine): ShownLine {
    return {
        ...line, top: Math.round(line.top), bottom: Math.round(line.bottom),
        cells: line.cells.map(({ key, left, right }) => ({ key, left: Math.round(left), right: Math.round(right) })),
    };
}

/** The lines of the pages in view of `sheet`, the notes shown now, on the screen, and what is printed over and under them; none that is under clean paper or the next page's half. */
export function linesSeen(geometry: ScoreGeometry, sheet: Sheet): ShownLine[] {
    const hidden = [...document.querySelectorAll(".cut-line, #ahead")].map((paper) => paper.getBoundingClientRect()).filter((box) => box.height > 0);
    const marks = sheet.marks.map((mark) => mark.getBoundingClientRect()).filter((box) => box.height > 0 && box.height < window.innerHeight / 2);
    return [...sheet.pages].flatMap(([number, page]) => {
        const paper = page.getBoundingClientRect();
        const lines = [...printedOn(page, number, paper), ...geometry.systems.flatMap((system, index) => (system.page === number ? [lineOn(geometry, index, sheet, paper)] : []))]
            .sort((one, other) => one.staves.top - other.staves.top);
        const reach = reachOfLines(lines, marks.filter((box) => meets(box, paper)));
        return lines.map((line, index) => wholePixels({ ...line, ...reach[index] }));
    }).filter((line) => !hidden.some((paper) => paper.top < line.staves.bottom && paper.bottom > line.staves.top && line.cells.some((cell) => cell.right > paper.left && cell.left < paper.right)));
}

function lineOn(geometry: ScoreGeometry, index: number, sheet: Sheet, paper: Rect): ShownLine {
    const { x, y } = sheet.corner;
    const system = geometry.systems[index];
    const bars = system.bars.map((bar) => geometry.bars[bar]);
    const box = lineBox(geometry, index);
    const begins = Math.max(bars[0].left + x, ...[...sheet.measures.get(bars[0].id)?.querySelectorAll(SIGNS) ?? []].map((sign) => sign.getBoundingClientRect()).filter((sign) => sign.width > 0).map((sign) => sign.right));
    // The last barline whole: it is drawn past the bar's own edge.
    const last = [...sheet.measures.get(bars[bars.length - 1].id)?.querySelectorAll(":scope > .barLine") ?? []].map((line) => line.getBoundingClientRect().right + 1);
    const ends = Math.max(bars[bars.length - 1].right + x, ...last);
    const cells: Cell[] = [
        { key: "signs", left: Math.min(paper.left, begins), right: begins },
        ...bars.map((bar, at) => ({ key: bar.tick, left: at === 0 ? begins : bars[at - 1].right + x, right: at === bars.length - 1 ? ends : bar.right + x })),
        { key: "end", left: ends, right: Math.max(ends, paper.right) },
    ];
    return {
        page: system.page, ids: bars.map((bar) => bar.id), starts: bars[0].tick, cells,
        ink: { top: Math.min(...bars.map((bar) => bar.ink.top)) + y, bottom: box.bottom - lineSlack() + y },
        top: box.top + y, bottom: box.bottom + y, staves: { top: system.top + y, bottom: system.bottom + y },
    };
}

/** The title over the first page's lines and what stands under them: pieces of their own, which stay while the lines move. */
function printedOn(page: HTMLElement, number: number, paper: Rect): ShownLine[] {
    return PRINTED.flatMap((name) => {
        const box = page.querySelector(`g.${name}`)?.getBoundingClientRect();
        if (box === undefined || box.height === 0) {
            return [];
        }
        const span: Span = { top: box.top, bottom: box.bottom };
        return [{ page: number, ids: [], starts: `${name} ${number}`, staves: span, ink: span, ...span, cells: [{ key: "signs" as const, left: paper.left, right: paper.right }] }];
    });
}

/** The first bar of each line of the whole piece, by its tick: what makes other lines. */
export function lineStarts(): number[] {
    const geometry = state.geometry;
    return geometry === null ? [] : geometry.systems.map((system) => geometry.bars[system.bars[0]].tick);
}

/** What `box` of the screen shows of `line` and what lies over it, on the page's paper: a picture of its size, nothing past its edges. */
export function pictureOf(sheet: Sheet, line: ShownLine, box: Rect): HTMLElement {
    const picture = document.createElement("div");
    picture.className = "piece";
    const corner = { x: box.left, y: box.top };
    stand(picture, box, { x: 0, y: 0 });
    const page = sheet.pages.get(line.page);
    const notes = page === undefined ? null : notesOf(page, sheet, line, box);
    if (page !== undefined && notes !== null) {
        const paper = page.cloneNode(false) as HTMLElement;
        stand(paper, page.getBoundingClientRect(), corner);
        paper.append(notes);
        picture.append(paper);
    }
    const over = document.createElement("div");
    over.className = "document";
    at(over, { x: sheet.corner.x - corner.x, y: sheet.corner.y - corner.y });
    over.append(...strokesIn(sheet.ink, box), ...sheet.marks.filter((mark) => meets(mark.getBoundingClientRect(), box, MARK_REACH_PX)).map((mark) => withoutIds(mark.cloneNode(true) as Element)));
    picture.append(over);
    return picture;
}

/** A copy of the page's picture with only what of `line` shows in `box`: the bars in it whole, of the others what hangs over (a slur, a barline), and the line's own signs. */
function notesOf(page: HTMLElement, sheet: Sheet, line: ShownLine, box: Rect): Element | null {
    const svg = page.querySelector(":scope > svg");
    if (svg === null) {
        return null;
    }
    const system = sheet.measures.get(line.ids[0] ?? "")?.closest("g.system");
    const parts = system === undefined || system === null ? PRINTED.flatMap((name) => (line.starts === `${name} ${line.page}` ? [...page.querySelectorAll(`g.${name}`)] : [])) : [system];
    const copies = parts.map((part) => (part === system ? systemIn(system, box) : withoutIds(part.cloneNode(true) as Element)));
    if (copies.length === 0) {
        return null;
    }
    // The part in what holds it, each with its own transform and view, up to the picture.
    let held: Element[] = copies;
    for (let around: Element | null = parts[0].parentElement; around !== null; around = around.parentElement) {
        const shell = around.cloneNode(false) as Element;
        if (around !== svg) {
            shell.removeAttribute("id");
        }
        shell.append(...held);
        held = [shell];
        if (around === svg) {
            return shell;
        }
    }
    return null;
}

function systemIn(system: Element, box: Rect): Element {
    const shell = system.cloneNode(false) as Element;
    const inside = (part: Element): boolean => meets(part.getBoundingClientRect(), box, 1);
    for (const part of system.children) {
        if (!part.matches(".measure")) {
            if (inside(part)) {
                shell.append(part.cloneNode(true));
            }
            continue;
        }
        const staff = part.querySelector(":scope > .staff")?.getBoundingClientRect();
        if (staff !== undefined && staff.right > box.left + 1 && staff.left < box.right - 1) {
            shell.append(part.cloneNode(true));
            continue;
        }
        const over = [...part.children].filter((sign) => !sign.matches(".staff") && inside(sign));
        if (over.length > 0) {
            const bar = part.cloneNode(false) as Element;
            bar.append(...over.map((sign) => sign.cloneNode(true)));
            shell.append(bar);
        }
    }
    return withoutIds(shell);
}

/** The musician's strokes that reach into `box`, in their layers. */
function strokesIn(ink: SVGElement | null, box: Rect): Element[] {
    const inside = ink === null ? [] : [...ink.querySelectorAll("path")].filter((path) => meets(path.getBoundingClientRect(), box));
    if (ink === null || inside.length === 0) {
        return [];
    }
    const layer = withoutIds(ink.cloneNode(false) as Element);
    layer.classList.add("ink");
    const highlights = ink.querySelector(".highlights")?.cloneNode(false) as Element | undefined;
    for (const path of inside) {
        (path.parentNode === ink || highlights === undefined ? layer : highlights).append(path.cloneNode(true));
    }
    if (highlights !== undefined) {
        layer.prepend(highlights);
    }
    return [layer];
}
