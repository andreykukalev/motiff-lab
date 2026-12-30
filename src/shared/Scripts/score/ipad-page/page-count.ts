// «Счёт над нотами» (brief 4.4.14; canvas B-43, TL-03): the count written over the top staff, each beat's number
// and, where a bar divides the beat, the syllables between. It is the app's layer, never part of the engraving: marks
// laid over the pages (Web/score.css `.count-mark`), as large as the notes ask for (page-help-type.ts), placed again whenever the pages are laid out and
// engraving nothing. music-core counts (`rhythm.count`: where each mark stands and what it says, and where the count changes); this
// only puts each at its tick over the system that holds it, all of them or, for «Начало страницы», those of the page's first
// system and from each change to the end of its system. In «Лентой» the first system is the top one on the screen, which changes
// as the notes scroll: every mark is laid and those of the other systems wait unseen, so what is written at the notes keeps
// clear of them all and stays where it is. Hidden while sight-reading (score.css), as the place's other marks,
// and over the notes hidden (brief 4.9.1: with the notes goes all that is tied to them; page-closed.ts says when).
import { overlayMark } from "../playheads.js";
import type { PageCommands } from "../page-contract.js";
import type { PageCountMark } from "../page-tool-marks.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { closing } from "./page-closed-state.js";
import { betweenSize, helpSize } from "./page-help-type.js";
import { state } from "./page-state.js";
import { turningPages } from "./page-turning.js";

const COUNT_CLASS = "count-mark";
/** How high a mark reaches over the staff, in its own sizes: its line and the space under it. */
const MARK_HEIGHT = 1.5;

let shown: Parameters<PageCommands["count"]>[0] = {};
/** In «Лентой» with «Начало страницы»: the marks that show only while their system is the top one, by system. */
const waiting = new Map<number, HTMLElement[]>();
/** The system whose waiting marks show; null for none. */
let topShown: number | null = null;

/** The count to show: its marks { at, text, kind } in the piece's ticks, none to take it away; with `top`, at the top of the page alone and from each of the `changes`. Answers how many it placed. */
export function count(asked: Parameters<PageCommands["count"]>[0]): number {
    shown = asked;
    return placeCount();
}

/** Puts the count's marks where their ticks are on the pages now; none over the notes hidden. Answers how many it placed, those waiting for their system to be the top one too. */
export function placeCount(): number {
    for (const old of document.querySelectorAll(`body > .${COUNT_CLASS}`)) {
        old.remove();
    }
    waiting.clear();
    topShown = null;
    const geometry = state.geometry;
    const timeline = state.timeline;
    const marks = shown.marks ?? [];
    if (geometry === null || timeline === null || marks.length === 0) {
        return 0;
    }
    const strip = !turningPages();
    const from = shown.top === true ? changedFrom(geometry, shown.changes ?? []) : null;
    const sizes = new Map<string, string>();
    let placed = 0;
    for (const mark of marks) {
        const at = isHidden(mark.at) ? undefined : geometry.playhead(mark.at, (id) => timeline.onsetOf(id));
        if (at === undefined) {
            continue;
        }
        const system = at.bar.system;
        const always = from === null || mark.at >= (from.get(system) ?? Infinity);
        if (!always && !strip && !startsPage(geometry, system)) {
            continue;
        }
        const element = elementOf(mark, at.bar.staves[0]?.space ?? 0, sizes);
        element.style.left = `${at.x}px`;
        element.style.top = `${at.top}px`;
        if (!always && strip) {
            element.dataset.waiting = "";
            waiting.set(system, [...(waiting.get(system) ?? []), element]);
        }
        document.body.append(element);
        placed += 1;
    }
    showTopSystem();
    return placed;
}

/** The notes scrolled, or the marks were placed: in «Лентой» the marks of the top system on the screen show, and those of the one before wait again. */
export function showTopSystem(): void {
    if (waiting.size === 0) {
        return;
    }
    const top = topSystem(state.geometry?.systems ?? []);
    if (top === topShown) {
        return;
    }
    waiting.get(topShown ?? -1)?.forEach((element) => { element.dataset.waiting = ""; });
    waiting.get(top)?.forEach((element) => { delete element.dataset.waiting; });
    topShown = top;
}

/** The first system on the screen with its count; the one across the screen's top where none begins on it. */
function topSystem(systems: ScoreGeometry["systems"]): number {
    const [first] = waiting.values();
    const over = Number.parseFloat(first?.[0]?.style.fontSize ?? "") * MARK_HEIGHT || 0;
    const whole = systems.findIndex((system) => system.top - over >= window.scrollY && system.top < window.scrollY + window.innerHeight);
    return whole >= 0 ? whole : systems.findIndex((system) => system.bottom > window.scrollY);
}

/** From which tick each system with a change is counted to its end: its first change. */
function changedFrom(geometry: ScoreGeometry, changes: readonly number[]): Map<number, number> {
    const from = new Map<number, number>();
    for (const change of changes) {
        const system = geometry.bars.find((bar) => bar.tick <= change && change < bar.end)?.system;
        if (system !== undefined) {
            from.set(system, Math.min(from.get(system) ?? Infinity, change));
        }
    }
    return from;
}

function startsPage(geometry: ScoreGeometry, system: number): boolean {
    return geometry.systems[system - 1]?.page !== geometry.systems[system]?.page;
}

/** Whether the notes at `tick` are hidden now. */
function isHidden(tick: number): boolean {
    return closing.now !== null && closing.now.start <= tick && tick < closing.now.end;
}

/** A mark made, not on the page yet; `sizes` holds those worked out in this drawing. */
function elementOf(mark: PageCountMark, space: number, sizes: Map<string, string>): HTMLElement {
    const element = overlayMark(COUNT_CLASS);
    element.textContent = mark.text;
    element.dataset.kind = mark.kind;
    const beat = mark.kind === "beat";
    const size = sizes.get(`${beat} ${space}`) ?? `${beat ? helpSize(space) : betweenSize(space)}px`;
    sizes.set(`${beat} ${space}`, size);
    element.style.fontSize = size;
    element.hidden = false;
    return element;
}
