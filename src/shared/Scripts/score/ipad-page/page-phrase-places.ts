// Where the signs of the musician's phrases stand on the iPad's score page (page-phrases.ts, page-phrase-tool.ts): the
// kit's measures, where something starts and ends on the pages, and what is printed round it. Reads the page only;
// nothing here draws.
import type { Rect } from "../page-reader.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import type { SignAnchor, SignSizes } from "../phrase-signs.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { shown } from "./page-phrase-state.js";

/**
 * What is printed on a system that a number moves right of where it would lie on it: tempo, a volta's number, words,
 * rehearsal marks, bar numbers, and the notes, slurs and ornaments that reach up there; and what hangs under it, pedal
 * marks included, which the signs of the next system keep clear of.
 */
const PRINTED = "g.dir, g.dynam, g.reh, g.harm, g.mNum, g.ending text, g.fermata, g.note, g.chord, g.rest, g.beam, g.ledgerLines, "
    + "g.slur, g.tie, g.tuplet, g.octave, g.pedal, g.hairpin, g.fing, g.artic, g.trill, g.mordent, g.turn";

/** The headings' place among what is read of each system, which are numbered from 0. */
const HEADINGS = -1;

/** The signs' measures, the kit's tokens read from the page. */
export function sizes(): SignSizes {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    return {
        numberRight: measure("polka-measure-phrase-number-right"), numberAbove: measure("polka-measure-phrase-number-above"),
        commaLeft: measure("polka-measure-phrase-comma-left"), commaAbove: measure("polka-measure-phrase-comma-above"),
        partLeft: measure("polka-measure-phrase-part-left"), partAbove: measure("polka-measure-phrase-part-above"),
        gap: measure("polka-space-sm"), target: measure("h-touch"),
    };
}

/** When the note `id` starts, by the page's timeline. */
export function onsetOf(id: string): number | undefined {
    return state.timeline?.onsetOf(id);
}

/** Where the notes that start at `tick` in `bar` begin across: their heads' left, else where that moment is in the bar. */
export function noteLeft(geometry: ScoreGeometry, bar: ScoreBar, tick: number): number {
    const index = geometry.bars.indexOf(bar);
    const heads = geometry.notes.filter((note) => note.bar === index && onsetOf(note.id) === tick).map((note) => note.left);
    return heads.length > 0 ? Math.min(...heads) : geometry.playhead(tick, onsetOf)?.x ?? bar.left;
}

function anchorIn(bar: ScoreBar, x: number): SignAnchor & { bar: ScoreBar } {
    return { system: bar.system, x, staffTop: bar.staves[0]?.top ?? bar.top, limit: bar.right, bar };
}

/** Where something starts at `tick`: at its bar's left barline, or at its note inside the bar; null off the pages. */
export function startAnchor(geometry: ScoreGeometry, tick: number): (SignAnchor & { bar: ScoreBar }) | null {
    const bar = geometry.barAt(tick);
    return bar === undefined ? null : anchorIn(bar, tick <= bar.tick ? bar.left : noteLeft(geometry, bar, tick));
}

/**
 * Where a bar ends: the piece's last one at the piece's end, once the app has told it. The last bar on the pages is
 * the piece's last only while no measure starts after it.
 */
export function endOf(bar: ScoreBar): number {
    if (Number.isFinite(bar.end) || shown.pieceEnd === null || shown.pieceEnd <= bar.tick || state.timeline?.measureAfter(bar.tick) !== false) {
        return bar.end;
    }
    return shown.pieceEnd;
}

/** Where something ends at `tick`, in the bar it closes: at that bar's right barline, or at the note inside it. */
export function endAnchor(geometry: ScoreGeometry, tick: number): (SignAnchor & { bar: ScoreBar }) | null {
    const bar = geometry.barAt(tick - 1);
    return bar === undefined ? null : anchorIn(bar, tick >= endOf(bar) ? bar.right : noteLeft(geometry, bar, tick));
}

/**
 * The boxes of what is engraved on a bar's system and of the musician's own digits at its notes, which stand there as if
 * printed, in the document's pixels, read once for each system drawn on: what a sign by hand over it moves past.
 */
export function engravedOn(bar: ScoreBar, seen: Map<number, Rect[]>): Rect[] {
    let boxes = seen.get(bar.system);
    if (boxes === undefined) {
        const system = systemOf(bar);
        boxes = [...boxesOf(system?.querySelectorAll(PRINTED) ?? []), ...tempoBoxes(system), ...boxesOf(document.querySelectorAll(`body > .head-mark.own[data-system="${bar.system}"]`))];
        seen.set(bar.system, boxes);
    }
    return boxes;
}

/** `engravedOn` with the pages' headings (the title and what stands beside it), which only the musician's signs have their system moved from. */
export function printedOn(bar: ScoreBar, seen: Map<number, Rect[]>): Rect[] {
    let headings = seen.get(HEADINGS);
    if (headings === undefined) {
        headings = boxesOf(document.querySelectorAll("#pages g.pgHead text"));
        seen.set(HEADINGS, headings);
    }
    return [...engravedOn(bar, seen), ...headings];
}

/** The engraved system a bar is on. */
export function systemOf(bar: ScoreBar): Element | null | undefined {
    return document.querySelector(`#pages [id="${CSS.escape(bar.id)}"]`)?.closest("g.system");
}

/** What is printed on the system above a bar's, whose lowest notes hang where a sign over the bar comes; none over the first. */
export function printedAbove(geometry: ScoreGeometry, bar: ScoreBar, seen: Map<number, Rect[]>): Rect[] {
    const above = geometry.bars.find((other) => other.system === bar.system - 1);
    return above === undefined ? [] : printedOn(above, seen);
}

/** The bars' staves of a system, each from its top staff to its lowest. */
export function stavesOn(geometry: ScoreGeometry, system: number): Rect[] {
    return geometry.bars.filter((other) => other.system === system)
        .map((other) => ({ left: other.left, right: other.right, top: other.staves[0]?.top ?? other.top, bottom: systemBottom(other) }));
}

/**
 * The room round a bar's system: how far up and down something by it may stand, to the staves of the systems over and
 * under it, and what is printed on those two. Side by side with another page, the system before or after stands beside
 * this one, not over or under it.
 */
export function roomRound(geometry: ScoreGeometry, bar: ScoreBar, seen: Map<number, Rect[]>): { ceiling: number; floor: number; printed: Rect[] } {
    const next = geometry.bars.find((other) => other.system === bar.system + 1);
    const before = geometry.bars.find((other) => other.system === bar.system - 1);
    const top = next === undefined ? Infinity : next.staves[0]?.top ?? next.top;
    const bottom = before === undefined ? 0 : systemBottom(before);
    return {
        ceiling: bottom <= bar.top ? bottom : 0, floor: top >= bar.bottom ? top : Infinity,
        printed: [...printedAbove(geometry, bar, seen), ...(next === undefined ? [] : printedOn(next, seen))],
    };
}

/** The page a bar is on, in the document's pixels; undefined while it is not shown. */
export function pageOf(bar: ScoreBar): Rect | undefined {
    return boxesOf(document.querySelectorAll(`#pages > .page[data-page="${bar.page}"]`)).at(0);
}

/**
 * The tempo marks' boxes: as high as their words on their line. The note in one is a glyph of the music font, whose own
 * box is thrice as high as what it prints and would send the first phrase's name away from its number.
 */
export function tempoBoxes(system: Element | null | undefined): Rect[] {
    return [...system?.querySelectorAll<SVGTextElement>("g.tempo text") ?? []].flatMap((text) => {
        const matrix = text.getScreenCTM();
        const size = Math.max(...[...text.querySelectorAll("[font-size]")].map((part) => Number.parseFloat(part.getAttribute("font-size") ?? "")));
        const line = Number.parseFloat(text.getAttribute("y") ?? "");
        const drawn = boxesOf([text]);
        if (matrix === null || !Number.isFinite(size) || !Number.isFinite(line)) {
            return drawn;
        }
        const at = (y: number): number => matrix.d * y + matrix.f + window.scrollY;
        return drawn.map((box) => ({ ...box, top: Math.max(box.top, at(line - size)), bottom: Math.min(box.bottom, at(line + size / 3)) }));
    });
}

/** Where elements are now, in the document's pixels, those that show nothing left out. */
export function boxesOf(elements: Iterable<Element>): Rect[] {
    return [...elements].map((element) => element.getBoundingClientRect())
        .filter((box) => box.width > 0 || box.height > 0)
        .map((box) => ({ left: box.left + window.scrollX, top: box.top + window.scrollY, right: box.right + window.scrollX, bottom: box.bottom + window.scrollY }));
}

/** Where a system ends across: its last bar's right edge. */
export function systemRight(geometry: ScoreGeometry, system: number): number {
    return Math.max(...geometry.bars.filter((bar) => bar.system === system).map((bar) => bar.right));
}

/** Where the lowest staff of a bar's system ends. */
export function systemBottom(bar: ScoreBar): number {
    return bar.staves.length > 0 ? Math.max(...bar.staves.map((staff) => staff.bottom)) : bar.bottom;
}
