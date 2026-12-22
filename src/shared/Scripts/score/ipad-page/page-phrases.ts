// The signs of the musician's own phrases on the iPad's score page (kit «Полка», «Знак своей фразы» and «Части фразы»;
// canvas F-01…F-13, B-17; brief 4.3.4, 4.3.9, 4.3.11, 4.3.19), drawn over the pages, never by engraving them again:
// at each phrase's start its number by hand with its name, at its end a breath comma, at a part's boundary a short
// stroke, and on the chosen phrase alone its parts' letters (Scripts/score/phrase-signs.ts places them). A tap on a
// number names the phrase to Swift and a tap on a letter its part (page-taps.ts posts `phraseMark` and `partMark`),
// each in a touch target of its own that the place layer leaves alone. While the pencil's boundary tool is on (`tool`)
// the numbers take no tap and the boundaries stand as lines to tap and drag (page-phrase-tool.ts). Until a boundary
// stands at the piece's end the piece is unmarked after the last one (brief 4.3.11, 4.3.18; Andrei's answer of 22.12).
// «Разделить здесь» shows where the part's boundary would stand as a dashed line (`phraseSplit`). This module takes
// the page's commands, keeps what they say (page-phrase-state.ts, written here alone) and draws the signs; where they
// stand is page-phrase-places.ts. Nothing here changes the selection or the phrases.
import type { Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { PageCommands, PagePhraseMark, PagePhrasePart } from "../page-contract.js";
import { type SignSizes, placeSign, splitTargets, targetOver } from "../phrase-signs.js";
import { placeLabels } from "./page-labels.js";
import { state } from "./page-state.js";
import { button, moveTo, sign } from "./page-phrase-elements.js";
import { endAnchor, printedOn, sizes, startAnchor, systemBottom } from "./page-phrase-places.js";
import { shown } from "./page-phrase-state.js";
import { drawBoundaries, endDrag } from "./page-phrase-tool.js";

/** The breath comma as a pencil writes it (canvas F-01): a round head and a tail down to the left, on a 13×20 grid. */
const COMMA = '<svg viewBox="0 0 13 20" aria-hidden="true"><circle cx="7.4" cy="5" r="3.3"/>'
    + '<path d="M10.4 5.6c.4 4.2-2.2 8.4-6.6 11.2" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/></svg>';

/** Everything this module draws on the page. */
const DRAWN = "body > .phrase-sign, body > button.phrase-mark, body > button.phrase-boundary, body > .phrase-split";

/** Whether the signs are drawn again once the fonts they are set in have loaded. */
let awaitingFonts = false;

/**
 * The musician's phrases, each { number, tick, end, name, label, parts }, drawn where they start and end; none draws
 * none. `end` is where the piece ends. With `tool` the pencil's boundary tool is on, and `bars`, `pickupBeat` and
 * `boundary` are its words. Answers how many signs take a tap.
 */
export function phraseMarks({ phrases: given, end, tool: on, bars: numbered, pickupBeat, boundary }: Parameters<PageCommands["phraseMarks"]>[0]): number {
    shown.phrases = [...(given ?? [])].sort((a, b) => a.tick - b.tick);
    shown.pieceEnd = end ?? null;
    shown.tool = on === true;
    shown.bars = numbered ?? [];
    shown.pickupBeat = pickupBeat ?? null;
    shown.boundaryLabel = boundary ?? "";
    endDrag(false);
    document.body.toggleAttribute("data-phrase-tool", shown.tool);
    placePhrases();
    return document.querySelectorAll("body > button.phrase-mark, body > button.phrase-boundary").length;
}

/** The phrase the selection is or is a part of (`select`): its parts' letters show, the one before loses them. */
export function showSelectedPhrase(phrase: number | undefined): void {
    const now = phrase ?? null;
    if (now !== shown.selected) {
        shown.selected = now;
        placePhrases();
    }
}

/** «Разделить здесь» offered at `tick`: the part's boundary it would set, dashed; null takes the line away. */
export function phraseSplit({ tick }: Parameters<PageCommands["phraseSplit"]>[0]): boolean {
    shown.split = tick ?? null;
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

function clear(): void {
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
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
    for (const phrase of shown.phrases) {
        const parts = phrase.number === shown.selected ? phrase.parts ?? [] : [];
        made.push(...makeNumber(geometry, phrase, parts[0], measures, printed, targets));
        made.push(...makeLetters(geometry, phrase, parts.slice(1), measures, printed, targets));
        drawEnds(geometry, phrase, measures);
    }
    for (const move of made.map((measure) => measure())) {
        move();
    }
    if (shown.tool) {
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
    const at = shown.split === null ? null : endAnchor(geometry, shown.split);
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
