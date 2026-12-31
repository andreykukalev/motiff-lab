// Only whole systems at the foot of the notes while the panels are away (kit rules, «Скрыть панели», «Только целые строки»;
// canvas BP-11; Swift's `onlyWholeLines`) and in sight-reading (page-concert.ts, E-sight-5): clean paper over the one the
// foot cuts (the rule: ../cut-line.ts), in «Лентой» and on a page taller than the room. The notes are not laid out again and do not move. The paper is there while the notes stand:
// it goes as they scroll or are zoomed and comes once they rest. A touch of it is a touch of the empty paper, and nothing
// under it is taken (OWN_TARGETS).
import type { PageCommands } from "../page-contract.js";
import { backTop, type CutLine, cutLine } from "../cut-line.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { FootLine } from "../cut-line.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { roomInView } from "./page-layout.js";
import { paperTap } from "./page-sheet.js";
import { zoomed } from "./page-turning.js";
import { lineBox, lineSlack } from "./page-whole-line.js";

/** The panels are away: no system is cut. */
let away = false;
/**
 * The papers, one to a column of pages. One that is not needed is hidden and stays in the document: a finger that began on
 * it is told of there to its end, by which the turn of a page and the notes' rest are known (page-turning.ts `fingers`).
 */
const papers: HTMLElement[] = [];
/** What stands over a system's top staff, higher than its engraving and the phrases' numbers reach. */
const SIGNS = "body > :is(.label-sign, .label-mark, .phrase-sign, .phrase-mark, .place-mark, .marker, .note-frame, .check-frame, .check-flag, .perf-marker, .try-plate)";
/** The timer of the notes coming to rest. */
let resting = 0;

/** Swift says whether the panels are away (`on`). */
export function onlyWholeLines({ on }: Parameters<PageCommands["onlyWholeLines"]>[0]): void {
    away = on;
    coverCut();
}

/** Whether the view's foot cuts no system now. */
function only(): boolean {
    return away || document.body.hasAttribute("data-concert");
}

/** A column of the pages in view, from side to side of its share of the view, with the system the foot cuts in it and where the view a turn back begins. */
interface Column {
    left: number;
    right: number;
    cut: CutLine | null;
    back: number;
}

/** The columns of the pages in view: one, or two where the pages stand two to a row. */
function columns(): Column[] {
    const geometry = state.geometry;
    if (geometry === null) {
        return [];
    }
    const found = new Map<number, { left: number; right: number; pages: Map<number, number> }>();
    for (const page of document.querySelectorAll<HTMLElement>("#pages > .page")) {
        const box = page.getBoundingClientRect();
        if (box.right > 1 && box.left < window.innerWidth - 1 && box.bottom > 0 && box.top < window.innerHeight) {
            const column = found.get(Math.round(box.left)) ?? { left: box.left, right: box.right, pages: new Map<number, number>() };
            column.pages.set(Number(page.dataset.page), box.top + window.scrollY);
            found.set(Math.round(box.left), column);
        }
    }
    const across = [...found.values()].sort((a, b) => a.left - b.left);
    const signs = [...document.querySelectorAll(SIGNS)].map((sign) => sign.getBoundingClientRect());
    const view = { top: window.scrollY, foot: window.scrollY + roomInView() };
    return across.map(({ left, right, pages }, index) => {
        const before = across[index - 1];
        const after = across[index + 1];
        const over = signs.filter((sign) => sign.right > left && sign.left < right).map((sign) => sign.top + window.scrollY);
        const lines = geometry.systems.flatMap((system, at) => (pages.has(system.page) ? [withSigns(geometry, at, pages.get(system.page) ?? 0, over)] : []));
        return {
            left: before === undefined ? 0 : (before.right + left) / 2,
            right: after === undefined ? window.innerWidth : (right + after.left) / 2,
            cut: cutLine(lines, view, lineSlack()),
            back: backTop(lines, view, lineSlack()),
        };
    });
}

/** A system whole, from the highest of the signs over it (`signs`, their tops): those below the last staff of the system before it, or below the top of their page. */
function withSigns(geometry: ScoreGeometry, at: number, pageTop: number, signs: number[]): FootLine {
    const line = lineBox(geometry, at);
    const before = geometry.systems[at - 1];
    const above = before !== undefined && before.page === geometry.systems[at].page ? before.bottom : pageTop;
    return { ...line, top: Math.min(line.top, ...signs.filter((top) => top > above && top < line.top)) };
}

/**
 * How far a turn within a page goes, forward (`by` 1) or back (-1), in pixels: the room in view, or less far, so that the
 * system the view's foot, or its top on the way back, cuts stands whole in the next one.
 */
export function stepWithin(by: number): number {
    const room = roomInView();
    if (!only()) {
        return room;
    }
    const steps = columns().map(({ cut, back }) => (by < 0 ? window.scrollY - back : (cut?.next ?? Infinity) - window.scrollY));
    return Math.min(room, ...steps);
}

/** Lays the paper over the systems the foot cuts now, in place of what was laid; none while nothing asks for it (`only`) or the notes are zoomed. */
export function coverCut(): void {
    uncover();
    if (!only() || zoomed()) {
        return;
    }
    columns().forEach(({ left, right, cut }, index) => {
        if (cut !== null) {
            const paper = (papers[index] ??= newPaper());
            Object.assign(paper.style, {
                left: `${left + window.scrollX}px`, width: `${right - left}px`,
                top: `${cut.from}px`, height: `${window.scrollY + window.innerHeight - cut.from}px`,
            });
            paper.hidden = false;
        }
    });
}

function newPaper(): HTMLElement {
    const paper = document.createElement("div");
    paper.className = "cut-line";
    paper.setAttribute("aria-hidden", "true");
    paper.addEventListener("click", (event) => {
        event.stopPropagation();
        paperTap("paper");
    });
    document.body.append(paper);
    return paper;
}

function uncover(): void {
    window.clearTimeout(resting);
    papers.forEach((paper) => {
        paper.hidden = true;
    });
}

/** Once the notes stand still, with no finger on them. */
function coverSoon(): void {
    window.clearTimeout(resting);
    resting = window.setTimeout(() => (state.touching ? coverSoon() : coverCut()), Number.parseFloat(token("t-base")) || 0);
}

/** Listens to the scroll and the pinch: the paper goes, and comes back once the notes rest. */
export function listenCutLine(): void {
    const moved = (): void => {
        if (only()) {
            uncover();
            coverSoon();
        }
    };
    window.addEventListener("scroll", moved, { passive: true });
    window.visualViewport?.addEventListener("resize", moved);
}
