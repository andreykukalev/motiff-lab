// The signs of the musician's own phrases on the iPad's score page (kit «Полка», «Знак своей фразы» and «Части фразы»;
// canvas F-01…F-13, B-17; brief 4.3.4, 4.3.9, 4.3.11, 4.3.19), drawn over the pages, never by engraving them again:
// at each phrase's start its number by hand with its name, at its end a breath comma, at a part's boundary a short
// stroke, and on the chosen phrase alone its parts' letters (Scripts/score/phrase-signs.ts places them). A tap on a
// number names the phrase to Swift and a tap on a letter its part (page-taps.ts posts `phraseMark` and `partMark`),
// each in a touch target of its own that the place layer leaves alone. While the pencil's boundary tool is on (`tool`)
// the numbers take no tap: every boundary stands as a line with a ring at its foot, a tap sets a boundary at the nearest
// barline or note or takes away the one there (`phraseBoundary`), and a boundary dragged by its line goes to another
// one, the two phrases it would make written beside the finger (`phraseMoved`). The piece's last barline is a stop too:
// a boundary there closes the last phrase, and until one stands there the piece is unmarked after the last boundary
// (brief 4.3.11, 4.3.18; Andrei's answer of 22.12). «Разделить здесь» shows where the part's boundary would stand as a
// dashed line (`phraseSplit`). Nothing here changes the selection or the phrases.
import type { Rect } from "../page-reader.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import type { PageCommands, PagePhraseMark, PagePhrasePart } from "../page-contract.js";
import {
    type NumberedBar, type SignAnchor, type SignSizes,
    boundaryCaption, boundaryDrop, boundaryTap, placeSign, splitTargets, stopIn, targetOver,
} from "../phrase-signs.js";
import { HOLD_SLOP } from "../../selection/selection-gesture.js";
import { token } from "../../layout/tokens.js";
import { placeLabels } from "./page-labels.js";
import { documentPoint, post, state } from "./page-state.js";

/**
 * What is printed on a system that a number moves right of where it would lie on it: tempo, a volta's number, words,
 * rehearsal marks, bar numbers, and the notes, slurs and ornaments that reach up there.
 */
const PRINTED = "g.tempo, g.dir, g.dynam, g.reh, g.harm, g.mNum, g.ending text, g.fermata, g.note, g.chord, g.rest, g.beam, g.ledgerLines, "
    + "g.slur, g.tie, g.tuplet, g.octave, g.fing, g.artic, g.trill, g.mordent, g.turn";

/** The breath comma as a pencil writes it (canvas F-01): a round head and a tail down to the left, on a 13×20 grid. */
const COMMA = '<svg viewBox="0 0 13 20" aria-hidden="true"><circle cx="7.4" cy="5" r="3.3"/>'
    + '<path d="M10.4 5.6c.4 4.2-2.2 8.4-6.6 11.2" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/></svg>';

/** Everything this module draws on the page. */
const DRAWN = "body > .phrase-sign, body > button.phrase-mark, body > button.phrase-boundary, body > .phrase-split";

let phrases: PagePhraseMark[] = [];
/** The pencil's boundary tool on: the boundaries stand as lines to tap and drag, the numbers take no tap. */
let tool = false;
/** The bars' starts with their printed numbers, for a dragged boundary's words; given while the tool is on. */
let bars: NumberedBar[] = [];
/**
 * Where the piece ends, as music-core has it: the page's last bar ends there (the pages do not know it, so that bar's
 * `end` is not finite), which makes its right barline a stop of the tool; null before the app has told it.
 */
let pieceEnd: number | null = null;
/** What a screen reader says of a boundary's line. */
let boundaryLabel = "";
/** The phrase the selection is, or whose part it is (Swift's `select`): its parts' letters show; null for none. */
let selected: number | null = null;
/** Where «Разделить здесь» would set a part's boundary; null while it is not offered. */
let split: number | null = null;
/** Whether the signs are drawn again once the fonts they are set in have loaded. */
let awaitingFonts = false;

/**
 * The musician's phrases, each { number, tick, end, name, label, parts }, drawn where they start and end; none draws
 * none. `end` is where the piece ends. With `tool` the pencil's boundary tool is on, and `bars` and `boundary` are its
 * words. Answers how many signs take a tap.
 */
export function phraseMarks({ phrases: given, end, tool: on, bars: numbered, boundary }: Parameters<PageCommands["phraseMarks"]>[0]): number {
    phrases = [...(given ?? [])].sort((a, b) => a.tick - b.tick);
    pieceEnd = end ?? null;
    tool = on === true;
    bars = numbered ?? [];
    boundaryLabel = boundary ?? "";
    endDrag(false);
    document.body.toggleAttribute("data-phrase-tool", tool);
    placePhrases();
    return document.querySelectorAll("body > button.phrase-mark, body > button.phrase-boundary").length;
}

/**
 * Whether the pencil's boundary tool is on: the place layer and the cursor take no press then (page-selection.ts).
 * Never in sight-reading (page-concert.ts, `data-concert`), where the boundaries are not shown: Swift puts the pencil
 * away as it starts, and the page takes no tap or drag for the tool there either.
 */
export function phraseToolOn(): boolean {
    return tool && !document.body.hasAttribute("data-concert");
}

/** The phrase the selection is or is a part of (`select`): its parts' letters show, the one before loses them. */
export function showSelectedPhrase(phrase: number | undefined): void {
    const now = phrase ?? null;
    if (now !== selected) {
        selected = now;
        placePhrases();
    }
}

/** «Разделить здесь» offered at `tick`: the part's boundary it would set, dashed; null takes the line away. */
export function phraseSplit({ tick }: Parameters<PageCommands["phraseSplit"]>[0]): boolean {
    split = tick ?? null;
    placePhrases();
    return document.querySelector("body > .phrase-split") !== null;
}

/**
 * Draws the signs again where the phrases are now, and once more when the fonts they are set in have loaded: a font
 * starts loading when a sign first uses it, and the signs' widths place them. That drawing waits for no fonts again.
 * The labels' signs keep clear of these (page-labels.ts), so they are placed again after each drawing.
 */
export function placePhrases(): void {
    const drawBoth = (): void => {
        draw();
        placeLabels();
    };
    drawBoth();
    if (document.fonts.status === "loading" && !awaitingFonts) {
        awaitingFonts = true;
        void document.fonts.ready.then(() => {
            drawBoth();
            awaitingFonts = false;
        });
    }
}

/** The touch targets of the phrases' numbers and letters now, in the document's pixels: a label's target keeps off them. */
export function phraseTargetBoxes(): Rect[] {
    return boxesOf("body > button.phrase-mark");
}

/** Where the phrases' numbers, names and letters lie now, in the document's pixels: what a label's sign moves past. */
export function phraseSignBoxes(): Rect[] {
    return boxesOf("body > .phrase-sign:is(.number, .name, .letter)");
}

function boxesOf(selector: string): Rect[] {
    return [...document.querySelectorAll(selector)].map((element) => element.getBoundingClientRect())
        .map((box) => ({ left: box.left + window.scrollX, top: box.top + window.scrollY, right: box.right + window.scrollX, bottom: box.bottom + window.scrollY }));
}

function sizes(): SignSizes {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    return {
        numberRight: measure("polka-measure-phrase-number-right"), numberAbove: measure("polka-measure-phrase-number-above"),
        commaLeft: measure("polka-measure-phrase-comma-left"), commaAbove: measure("polka-measure-phrase-comma-above"),
        partLeft: measure("polka-measure-phrase-part-left"), partAbove: measure("polka-measure-phrase-part-above"),
        gap: measure("polka-space-sm"), target: measure("h-touch"),
    };
}

function onsetOf(id: string): number | undefined {
    return state.timeline?.onsetOf(id);
}

/** Where the notes that start at `tick` in `bar` begin across: their heads' left, else where that moment is in the bar. */
function noteLeft(geometry: ScoreGeometry, bar: ScoreBar, tick: number): number {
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
function endOf(bar: ScoreBar): number {
    if (Number.isFinite(bar.end) || pieceEnd === null || pieceEnd <= bar.tick || state.timeline?.measureAfter(bar.tick) !== false) {
        return bar.end;
    }
    return pieceEnd;
}

/** Where something ends at `tick`, in the bar it closes: at that bar's right barline, or at the note inside it. */
function endAnchor(geometry: ScoreGeometry, tick: number): (SignAnchor & { bar: ScoreBar }) | null {
    const bar = geometry.barAt(tick - 1);
    return bar === undefined ? null : anchorIn(bar, tick >= endOf(bar) ? bar.right : noteLeft(geometry, bar, tick));
}

/** The boxes of what is printed on a bar's system, in the document's pixels, read once for each system drawn on. */
export function printedOn(bar: ScoreBar, seen: Map<number, Rect[]>): Rect[] {
    let boxes = seen.get(bar.system);
    if (boxes === undefined) {
        const system = document.querySelector(`#pages [id="${CSS.escape(bar.id)}"]`)?.closest("g.system");
        boxes = [...(system?.querySelectorAll(PRINTED) ?? [])].map((element) => element.getBoundingClientRect())
            .filter((box) => box.width > 0 || box.height > 0)
            .map((box) => ({ left: box.left + window.scrollX, top: box.top + window.scrollY, right: box.right + window.scrollX, bottom: box.bottom + window.scrollY }));
        seen.set(bar.system, boxes);
    }
    return boxes;
}

function clear(): void {
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
}

/** A sign's part on the page, not read out: `kind` is its class beside `phrase-sign`. */
function sign(kind: string, content: string, left = 0, top = 0): HTMLElement {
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

function moveTo(element: HTMLElement, left: number, top: number): void {
    element.style.left = `${left}px`;
    element.style.top = `${top}px`;
}

function button(kind: string, box: Rect, label: string): HTMLButtonElement {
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

/** A sign's touch target: where it is, what a screen reader says of it, and the phrase and part it selects. */
interface Target {
    rect: Rect;
    system: number;
    label: string;
    phrase: number;
    part?: number;
}

/**
 * A sign made and on the page, not yet in its place: called, it reads the sign's size and what is printed on its
 * system (reads only, never a write), and answers what moves the sign there and names its touch target.
 */
type Made = () => (() => void);

/** Every sign over the pages, and with the tool the boundaries' lines; the targets last, shared where they are close. */
function draw(): void {
    clear();
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    const measures = sizes();
    const printed = new Map<number, Rect[]>();
    const targets: Target[] = [];
    // Three passes, so the page is laid out once for all the signs and not once for each (docs/performance.md, a tap
    // answers within 100 ms): every sign is made, then all are measured with what is printed round them, then moved.
    const made: Made[] = [];
    for (const phrase of phrases) {
        const parts = phrase.number === selected ? phrase.parts ?? [] : [];
        made.push(...makeNumber(geometry, phrase, parts[0], measures, printed, targets));
        made.push(...makeLetters(geometry, phrase, parts.slice(1), measures, printed, targets));
        drawEnds(geometry, phrase, measures);
    }
    for (const move of made.map((measure) => measure())) {
        move();
    }
    if (tool) {
        drawBoundaries(geometry, measures);
    } else {
        drawTargets(targets);
    }
    drawSplit(geometry, measures);
}

/** A phrase's breath comma at its end, and a short stroke at each boundary of its parts. */
function drawEnds(geometry: ScoreGeometry, phrase: PagePhraseMark, measures: SignSizes): void {
    const end = endAnchor(geometry, phrase.end);
    if (end !== null) {
        sign("comma", COMMA, end.x - measures.commaLeft, end.staffTop - measures.commaAbove);
    }
    for (const part of (phrase.parts ?? []).slice(1)) {
        const cut = endAnchor(geometry, part.tick);
        if (cut !== null) {
            sign("part", "", cut.x - measures.partLeft, cut.staffTop - measures.partAbove);
        }
    }
}

/** The numbers' and the letters' touch targets, close ones sharing the room between them. */
function drawTargets(targets: Target[]): void {
    splitTargets(targets);
    for (const target of targets) {
        const element = button("phrase-mark", target.rect, target.label);
        element.dataset.phrase = String(target.phrase);
        if (target.part !== undefined) {
            element.dataset.part = String(target.part);
        }
    }
}

/** A phrase's number with its name, and on the chosen phrase its first part's letter (`first`) right after the number. */
function makeNumber(geometry: ScoreGeometry, phrase: PagePhraseMark, first: PagePhrasePart | undefined, measures: SignSizes,
    printed: Map<number, Rect[]>, targets: Target[]): Made[] {
    const start = startAnchor(geometry, phrase.tick);
    if (start === null) {
        return [];
    }
    const number = sign("number", String(phrase.number));
    const letter = first === undefined ? null : sign("letter", first.letter);
    const name = phrase.name ? sign("name", phrase.name) : null;
    return [() => {
        const ink = { number: number.offsetWidth, letter: letter?.offsetWidth ?? 0, name: name?.offsetWidth ?? 0, height: number.offsetHeight };
        const high = { letter: letter?.offsetHeight ?? 0, name: name?.offsetHeight ?? 0 };
        const placed = placeSign(start, ink, printedOn(start.bar, printed), measures);
        const middle = placed.top + ink.height / 2;
        return () => {
            moveTo(number, placed.number, placed.top);
            // The number's target takes its name too, as on the canvas.
            const wide = letter === null ? placed.right - placed.number : ink.number;
            targets.push({ rect: targetOver(placed.number, wide, middle, measures.target), system: start.system, label: phrase.label, phrase: phrase.number });
            if (letter !== null && first !== undefined) {
                const left = placed.letter ?? placed.number;
                moveTo(letter, left, middle - high.letter / 2);
                targets.push({ rect: targetOver(left, ink.letter, middle, measures.target), system: start.system, label: first.label, phrase: phrase.number, part: first.index });
            }
            if (name !== null) {
                moveTo(name, placed.name ?? placed.number, middle - high.name / 2);
            }
        };
    }];
}

/** On the chosen phrase, the letter of each part after the first where the part starts. */
function makeLetters(geometry: ScoreGeometry, phrase: PagePhraseMark, parts: PagePhrasePart[], measures: SignSizes,
    printed: Map<number, Rect[]>, targets: Target[]): Made[] {
    const made: Made[] = [];
    for (const part of parts) {
        const at = startAnchor(geometry, part.tick);
        if (at === null) {
            continue;
        }
        const letter = sign("letter", part.letter);
        made.push(() => {
            const ink = { number: letter.offsetWidth, letter: 0, name: 0, height: letter.offsetHeight };
            const placed = placeSign(at, ink, printedOn(at.bar, printed), measures);
            return () => {
                moveTo(letter, placed.number, placed.top);
                targets.push({ rect: targetOver(placed.number, ink.number, placed.top + ink.height / 2, measures.target), system: at.system, label: part.label, phrase: phrase.number, part: part.index });
            };
        });
    }
    return made;
}

/** The dashed line where «Разделить здесь» would set a part's boundary, down its system. */
function drawSplit(geometry: ScoreGeometry, measures: SignSizes): void {
    const at = split === null ? null : endAnchor(geometry, split);
    if (at === null) {
        return;
    }
    const line = document.createElement("div");
    line.className = "phrase-split";
    line.setAttribute("aria-hidden", "true");
    moveTo(line, at.x - measures.partLeft, at.staffTop - measures.partAbove);
    line.style.height = `${systemBottom(at.bar) - at.staffTop + measures.partAbove}px`;
    document.body.append(line);
}

function systemBottom(bar: ScoreBar): number {
    return bar.staves.length > 0 ? Math.max(...bar.staves.map((staff) => staff.bottom)) : bar.bottom;
}

// MARK: the pencil's boundary tool

/** A boundary the tool shows: where it stands and whether it ends a phrase or divides one into parts. */
interface Boundary {
    at: number;
    /** The boundaries of its kind it may move between, with the ends it cannot pass. */
    around: number[];
    /** Whether the piece goes on unmarked after it (the last phrase's end). */
    last: boolean;
}

/**
 * Every boundary: each phrase's end between the piece's start and past its end (the last may stand at the end itself),
 * each part's between its phrase's ends.
 */
function boundaries(): Boundary[] {
    const ends = phrases.map((phrase) => phrase.end);
    const found: Boundary[] = ends.map((at, index) => ({ at, around: [0, ...ends, (pieceEnd ?? Infinity) + 1], last: index === ends.length - 1 }));
    for (const phrase of phrases) {
        const cuts = (phrase.parts ?? []).slice(1).map((part) => part.tick);
        found.push(...cuts.map((at) => ({ at, around: [phrase.tick, ...cuts, phrase.end], last: false })));
    }
    return found;
}

/** Each boundary as a line down its system with a ring at its foot (canvas B-17), a touch target wide. */
function drawBoundaries(geometry: ScoreGeometry, measures: SignSizes): void {
    const ring = Number.parseFloat(token("polka-measure-phrase-boundary-ring")) || 0;
    for (const boundary of boundaries()) {
        const at = endAnchor(geometry, boundary.at);
        if (at === null) {
            continue;
        }
        const top = at.staffTop - measures.commaAbove;
        const grip = button("phrase-boundary", { left: at.x - measures.target / 2, right: at.x + measures.target / 2, top, bottom: systemBottom(at.bar) + ring }, boundaryLabel);
        grip.dataset.at = String(boundary.at);
    }
}

/**
 * The stop of the boundary tool nearest a point: a barline or a note's start of the bar there; undefined off the bars.
 * In the piece's last bar its right barline is the piece's end: past the last note the boundary lands there and
 * closes the last phrase.
 */
function stopAt(geometry: ScoreGeometry, x: number, y: number): number | undefined {
    const bar = geometry.barNear(x, y);
    if (bar === undefined) {
        return undefined;
    }
    // The bar's time as the playhead crosses it (ScoreGeometry.tickAt), to the barline where it ends.
    const points = geometry.onsets(bar, onsetOf).map((tick) => ({ tick, x: geometry.playhead(tick, onsetOf)?.x ?? bar.left }));
    return stopIn({ ...bar, end: endOf(bar) }, points, x);
}

/**
 * A tap while the boundary tool is on (page-taps.ts): on a boundary's line it takes that boundary away, on a bar it
 * sets one at the nearest barline or note, or takes away the one there. False while the tool is off, and in
 * sight-reading: the tap is the page's. With the tool on a tap never places the cursor or chooses a bar.
 */
export function phraseToolTap(event: MouseEvent, target: Element | null, bar: ScoreBar | undefined): boolean {
    if (!phraseToolOn()) {
        return false;
    }
    if (swallowNextClick) {
        swallowNextClick = false;
        return true;
    }
    const geometry = state.geometry;
    const grip = target?.closest<HTMLElement>("button.phrase-boundary");
    if (grip) {
        post({ phraseBoundary: { remove: Number(grip.dataset.at) } });
    } else if (geometry !== null && bar !== undefined) {
        const point = documentPoint(event);
        const at = stopAt(geometry, point.x, point.y);
        const asked = at === undefined ? null : boundaryTap(boundaries().map((boundary) => boundary.at), at);
        if (asked !== null) {
            post({ phraseBoundary: asked });
        }
    }
    return true;
}

/** The boundary a pointer holds by its line: where the press came down, and where it would be let go now. */
let drag: { pointer: number; boundary: Boundary; x: number; y: number; moving: boolean; to: number | null } | null = null;
/** The click that ends a drag of a boundary is no tap on it. */
let swallowNextClick = false;

/** Listens for a boundary's line taken and dragged while the tool is on; once it moves, the page stays still under it. */
export function listenPhraseTool(): void {
    document.body.addEventListener("pointerdown", (event) => {
        const grip = event.target instanceof Element ? event.target.closest<HTMLElement>("button.phrase-boundary") : null;
        const geometry = state.geometry;
        const boundary = grip === null || geometry === null ? undefined : boundaries().find((each) => String(each.at) === grip.dataset.at);
        if (!phraseToolOn() || boundary === undefined || (event.pointerType === "mouse" && event.button !== 0)) {
            return;
        }
        endDrag(false);
        swallowNextClick = false;
        drag = { pointer: event.pointerId, boundary, ...documentPoint(event), moving: false, to: null };
    });
    window.addEventListener("pointermove", (event) => {
        if (drag?.pointer === event.pointerId) {
            moveDrag(documentPoint(event));
        }
    });
    window.addEventListener("pointerup", (event) => {
        if (drag?.pointer === event.pointerId) {
            endDrag(true);
        }
    });
    window.addEventListener("pointercancel", (event) => {
        if (drag?.pointer === event.pointerId) {
            endDrag(false);
        }
    });
}

/** The boundary follows the pointer from stop to stop: a dashed line where it would stand, and the two phrases it would make. */
function moveDrag(point: { x: number; y: number }): void {
    const geometry = state.geometry;
    if (drag === null || geometry === null) {
        return;
    }
    if (!drag.moving && Math.hypot(point.x - drag.x, point.y - drag.y) <= HOLD_SLOP) {
        return;
    }
    drag.moving = true;
    clearDragMarks();
    const { at, around, last } = drag.boundary;
    drag.to = boundaryDrop(around, at, stopAt(geometry, point.x, point.y));
    const where = drag.to === null ? null : endAnchor(geometry, drag.to);
    if (drag.to === null || where === null) {
        return;
    }
    const measures = sizes();
    const line = document.createElement("div");
    line.className = "phrase-split phrase-dragged";
    moveTo(line, where.x, where.staffTop - measures.commaAbove);
    line.style.height = `${systemBottom(where.bar) - where.staffTop + measures.commaAbove}px`;
    const index = around.indexOf(at);
    const words = boundaryCaption(bars, around[index - 1], drag.to, last ? drag.to : around[index + 1]);
    const caption = document.createElement("div");
    caption.className = "phrase-caption phrase-dragged";
    caption.textContent = words;
    caption.hidden = words === "";
    document.body.append(line, caption);
    moveTo(caption, point.x - caption.offsetWidth / 2, point.y - measures.target - caption.offsetHeight);
}

/** The drag ends: let go (`dropped`) where the boundary may stand, Swift moves it there; else everything stays. */
function endDrag(dropped: boolean): void {
    if (drag === null) {
        return;
    }
    const { boundary, moving, to } = drag;
    drag = null;
    clearDragMarks();
    swallowNextClick = dropped && moving;
    if (dropped && moving && to !== null) {
        post({ phraseMoved: { from: boundary.at, to } });
    }
}

function clearDragMarks(): void {
    for (const old of document.querySelectorAll("body > .phrase-dragged")) {
        old.remove();
    }
}
