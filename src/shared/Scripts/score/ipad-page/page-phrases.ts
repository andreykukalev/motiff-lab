// The signs of the musician's own phrases on the iPad's score page (kit «Полка», «Знак своей фразы» and «Части фразы»;
// canvas F-01…F-13, B-17; brief 4.3.4, 4.3.9, 4.3.11, 4.3.19), drawn over the pages, never by engraving them again:
// at each phrase's start its number by hand with its name, at its end a breath comma, at a part's boundary a short
// stroke, and on the chosen phrase alone its parts' letters (Scripts/score/phrase-signs.ts places them); and where a
// bookmark starts, of a phrase or of any other place, its flag, a sign that takes no tap (canvas NT-02). A tap on a
// number names the phrase to Swift and a tap on a letter its part (page-taps.ts posts `phraseMark` and `partMark`),
// each in a touch target of its own that the place layer leaves alone. While the pencil's boundary tool is on (`tool`)
// the numbers take no tap and the boundaries stand as lines to tap and drag (page-phrase-tool.ts). Until a boundary
// stands at the piece's end the piece is unmarked after the last one (brief 4.3.11, 4.3.18; Andrei's answer of 22.12).
// «Разделить здесь» shows where the part's boundary would stand as a dashed line (`phraseSplit`). This module takes
// the page's commands, keeps what they say (page-phrase-state.ts, written here alone) and draws the signs; where they
// stand is page-phrase-places.ts. Nothing here changes the selection or the phrases.
import type { Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { PageCommands } from "../page-contract.js";
import type { PagePhraseMark, PagePhrasePart } from "../page-sign-marks.js";
import { type SignAnchor, type SignSizes, splitTargets } from "../phrase-signs.js";
import { token } from "../../layout/tokens.js";
import { placeLabels } from "./page-labels.js";
import { placeMarks, placeOwnDigits } from "./page-head-marks.js";
import { placeChordsAmongSigns } from "./page-chords.js";
import { drawLeadBarAmongSigns } from "./page-lead-bar.js";
import { drawDoubts } from "./page-doubts.js";
import { state } from "./page-state.js";
import { type Made, button, cutTo, moveTo, sign } from "./page-phrase-elements.js";
import { flagOf, makeFlags, putFlag } from "./page-flags.js";
import { endAnchor, sizes, startAnchor, systemBottom, systemRight } from "./page-phrase-places.js";
import { shown } from "./page-phrase-state.js";
import { drawBoundaries, endDrag } from "./page-phrase-tool.js";
import { type SignDrawing, pressOver, standOver } from "./page-sign-drawing.js";
import { measureSignRooms } from "./page-sign-room.js";

/** The breath comma as a pencil writes it (canvas F-01): a round head and a tail down to the left, on a 13×20 grid. */
const COMMA = '<svg viewBox="0 0 13 20" aria-hidden="true"><circle cx="7.4" cy="5" r="3.3"/>'
    + '<path d="M10.4 5.6c.4 4.2-2.2 8.4-6.6 11.2" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/></svg>';

/** Everything this module draws on the page. */
const DRAWN = "body > .phrase-sign, body > button.phrase-mark, body > button.phrase-boundary, body > .phrase-split";

/** Whether the signs are drawn again once the fonts they are set in have loaded. */
let awaitingFonts = false;
/** What follows the drawing made once the fonts are there, which no command waits for. */
let afterFonts = (): void => {};

/** Has `run` follow the drawing made once the fonts are there: page.ts gives page-layout.ts `roomForSigns`, as after a command. */
export function followFonts(run: () => void): void {
    afterFonts = run;
}

/**
 * The musician's phrases, each { number, tick, end, name, label, parts }, drawn where they start and end; none draws
 * none. `end` is where the piece ends. `bars` name a stretch led over the notes. With `tool` the pencil's
 * boundary tool is on, and `boundary` is its word. Answers how many signs take a tap.
 */
export function phraseMarks({ phrases: given, end, tool: on, bars: numbered, boundary }: Parameters<PageCommands["phraseMarks"]>[0]): number {
    shown.phrases = [...(given ?? [])].sort((a, b) => a.tick - b.tick);
    shown.pieceEnd = end ?? null;
    shown.tool = on === true;
    shown.bars = numbered ?? [];
    shown.boundaryLabel = boundary ?? "";
    endDrag(false);
    document.body.toggleAttribute("data-phrase-tool", shown.tool);
    placePhrases();
    return document.querySelectorAll("body > button.phrase-mark, body > button.phrase-boundary").length;
}

/** Where the bookmarks start, each once whatever stands there: a flag by the number or the letter that is there, else alone. Answers how many are drawn. */
export function bookmarks({ ticks }: Parameters<PageCommands["bookmarks"]>[0]): number {
    const now = new Set(ticks ?? []);
    // Told again with each drawing of the pages, which has drawn them already.
    if (now.size !== shown.flags.size || [...now].some((tick) => !shown.flags.has(tick))) {
        shown.flags = now;
        placePhrases();
    }
    return document.querySelectorAll("body > .phrase-sign.flag").length;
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
 * Draws the signs again where the phrases are now, clear of the musician's own digits (page-head-marks.ts) and over the labels'
 * signs (page-labels.ts), and once more when the fonts they are set in have loaded: a font starts loading when a sign first uses it,
 * and the signs' widths place them. That drawing waits for no fonts again. The app's marks at noteheads keep clear of both
 * (page-head-marks.ts), and the words of the bar before the place (page-lead-bar.ts), the numbers
 * of the bars read with doubts (page-doubts.ts) and the names of the round's chords (page-chords.ts) of all that is before
 * them, so they are placed again after each drawing. The systems do not move here: page-layout.ts `roomForSigns` follows a command.
 */
export function placePhrases(): void {
    const drawAll = (): void => {
        placeOwnDigits();
        draw();
        placeMarks();
        drawLeadBarAmongSigns();
        drawDoubts();
        placeChordsAmongSigns();
    };
    drawAll();
    if (document.fonts.status === "loading" && !awaitingFonts) {
        awaitingFonts = true;
        void document.fonts.ready.then(() => {
            drawAll();
            awaitingFonts = false;
            afterFonts();
        });
    }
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

/** Every sign over the pages, and with the tool the boundaries' lines; the targets last, shared where they are close; and the room the systems need for the signs. */
function draw(): void {
    clear();
    const { geometry } = state;
    const seen = new Map<number, Rect[]>();
    const labels = placeLabels(seen);
    if (geometry === null) {
        return;
    }
    const drawing: SignDrawing = { geometry, measures: sizes(), seen, labels, signs: [] };
    const targets: Target[] = [];
    // Three passes, so the page is laid out once for all the signs and not once for each (docs/performance.md, a tap
    // answers within 100 ms): every sign is made, then all are measured with what is printed round them, then moved.
    const made: Made[] = [];
    const ends = signEnds(geometry, drawing.measures);
    for (const phrase of shown.phrases) {
        const parts = partsShown(phrase);
        made.push(...makeNumber(drawing, phrase, parts[0], ends, targets));
        made.push(...makeLetters(drawing, phrase, parts.slice(1), targets));
        drawEnds(geometry, phrase, drawing.measures);
    }
    made.push(...makeFlags(drawing, new Set(signTicks())));
    for (const move of made.map((measure) => measure())) {
        move();
    }
    keepRoomForLetters(drawing);
    measureSignRooms(geometry, [...labels, ...drawing.signs], seen);
    if (shown.tool) {
        drawBoundaries(geometry, drawing.measures);
    } else {
        drawTargets(targets);
    }
    drawSplit(geometry, drawing.measures);
}

/** The room of the letters that do not show counts too: the systems do not move as a divided phrase is chosen. */
function keepRoomForLetters(drawing: SignDrawing): void {
    const size = Number.parseFloat(token("polka-measure-phrase-letter")) || 0;
    for (const phrase of shown.phrases.filter((each) => each.number !== shown.selected)) {
        for (const part of (phrase.parts ?? []).slice(1)) {
            const at = startAnchor(drawing.geometry, part.tick);
            if (at !== null) {
                standOver(drawing, at, { number: size, letter: 0, name: 0, height: size, nameHeight: 0 });
            }
        }
    }
}

/** The parts whose letters show: the chosen phrase's. */
function partsShown(phrase: PagePhraseMark): PagePhrasePart[] {
    return phrase.number === shown.selected ? phrase.parts ?? [] : [];
}

/** Where a number or a letter stands: a bookmark that starts there has its flag by it, any other a flag alone. */
function signTicks(): number[] {
    return shown.phrases.flatMap((phrase) => [phrase.tick, ...partsShown(phrase).slice(1).map((part) => part.tick)]);
}

/**
 * How far right the sign that starts at an anchor may reach: to the next number, letter or flag on its system, else to the
 * system's right edge.
 */
function signEnds(geometry: ScoreGeometry, measures: SignSizes): (start: SignAnchor) => number {
    const starts = [...new Set([...signTicks(), ...shown.flags])]
        .map((tick) => startAnchor(geometry, tick)).filter((start) => start !== null);
    return (start) => {
        const after = starts.filter((other) => other.system === start.system && other.x > start.x).map((other) => other.x + measures.numberRight);
        return Math.min(systemRight(geometry, start.system), ...after.map((left) => left - measures.gap));
    };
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
function makeNumber(drawing: SignDrawing, phrase: PagePhraseMark, first: PagePhrasePart | undefined, ends: (start: SignAnchor) => number, targets: Target[]): Made[] {
    const start = startAnchor(drawing.geometry, phrase.tick);
    if (start === null) {
        return [];
    }
    const number = sign("number", String(phrase.number));
    const letter = first === undefined ? null : sign("letter", first.letter);
    const flag = flagOf(phrase.tick);
    const name = phrase.name ? sign("name", phrase.name) : null;
    return [() => {
        const ink = { number: number.offsetWidth, letter: letter?.offsetWidth ?? 0, flag: flag?.offsetWidth ?? 0, name: name?.offsetWidth ?? 0, height: number.offsetHeight, nameHeight: name?.offsetHeight ?? 0 };
        const letterHeight = letter?.offsetHeight ?? 0;
        const flagHeight = flag?.offsetHeight ?? 0;
        const placed = standOver(drawing, start, ink, ends(start));
        const middle = placed.top + ink.height / 2;
        const press = (left: number, width: number): Rect => pressOver(drawing, start, placed, ink.height, left, width);
        return () => {
            moveTo(number, placed.number, placed.top);
            // The number's target takes its name too, as on the canvas.
            const wide = letter === null ? placed.right - placed.number : ink.number;
            targets.push({ rect: press(placed.number, wide), system: start.system, label: phrase.label, phrase: phrase.number });
            if (letter !== null && first !== undefined) {
                const left = placed.letter ?? placed.number;
                moveTo(letter, left, middle - letterHeight / 2);
                targets.push({ rect: press(left, ink.letter), system: start.system, label: first.label, phrase: phrase.number, part: first.index });
            }
            putFlag(flag, placed.flag, middle, flagHeight);
            if (name !== null && placed.name !== null) {
                moveTo(name, placed.name, middle - ink.nameHeight / 2);
                if (placed.nameWidth < ink.name) {
                    cutTo(name, placed.nameWidth);
                }
            } else {
                name?.remove();
            }
        };
    }];
}

/** On the chosen phrase, the letter of each part after the first where the part starts. */
function makeLetters(drawing: SignDrawing, phrase: PagePhraseMark, parts: PagePhrasePart[], targets: Target[]): Made[] {
    const made: Made[] = [];
    for (const part of parts) {
        const at = startAnchor(drawing.geometry, part.tick);
        if (at === null) {
            continue;
        }
        const letter = sign("letter", part.letter);
        const flag = flagOf(part.tick);
        made.push(() => {
            const ink = { number: letter.offsetWidth, letter: 0, flag: flag?.offsetWidth ?? 0, name: 0, height: letter.offsetHeight, nameHeight: 0 };
            const placed = standOver(drawing, at, ink);
            const flagHeight = flag?.offsetHeight ?? 0;
            return () => {
                moveTo(letter, placed.number, placed.top);
                putFlag(flag, placed.flag, placed.top + ink.height / 2, flagHeight);
                targets.push({ rect: pressOver(drawing, at, placed, ink.height, placed.number, ink.number), system: at.system, label: part.label, phrase: phrase.number, part: part.index });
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
