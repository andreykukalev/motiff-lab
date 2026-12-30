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
import { type SignAnchor, type SignSizes, placeSign, splitTargets, targetOver } from "../phrase-signs.js";
import { placeLabels } from "./page-labels.js";
import { placeMarks, placeOwnDigits } from "./page-head-marks.js";
import { placeChordsAmongSigns } from "./page-chords.js";
import { drawLeadBarAmongSigns } from "./page-lead-bar.js";
import { drawDoubts } from "./page-doubts.js";
import { state } from "./page-state.js";
import { type Made, button, cutTo, inkOf, moveTo, sign } from "./page-phrase-elements.js";
import { flagOf, makeFlags, putFlag } from "./page-flags.js";
import { type Surroundings, boxesOf, closeSystems, endAnchor, printedOn, sizes, startAnchor, systemBottom, systemRight } from "./page-phrase-places.js";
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
 * Draws the signs again where the phrases are now, clear of the musician's own digits (page-head-marks.ts), and once more
 * when the fonts they are set in have loaded: a font starts loading when a sign first uses it, and the signs' widths
 * place them. That drawing waits for no fonts again. The labels' signs keep clear of these (page-labels.ts), the app's
 * marks at noteheads of both (page-head-marks.ts), and the words of the bar before the place (page-lead-bar.ts), the numbers
 * of the bars read with doubts (page-doubts.ts) and the names of the round's chords (page-chords.ts) of all that is before
 * them, so they are placed again after each drawing.
 */
export function placePhrases(): void {
    const drawBoth = (): void => {
        placeOwnDigits();
        draw();
        placeLabels();
        placeMarks();
        drawLeadBarAmongSigns();
        drawDoubts();
        placeChordsAmongSigns();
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
    return boxesOf(document.querySelectorAll("body > button.phrase-mark"));
}

/** Where the phrases' numbers and letters and the bookmarks' flags lie now, in the document's pixels: what a label's sign moves past. */
export function phraseSignBoxes(): Rect[] {
    return boxesOf(document.querySelectorAll("body > .phrase-sign:is(.number, .letter, .flag)"));
}

/** A name by hand where it lies now, in the document's pixels: its box, and the part of it that nothing may meet. */
export interface WrittenName {
    name: HTMLElement;
    box: Rect;
    /** Its box, or its ink alone where it came down between close systems, just clear of what is round it. */
    ink: Rect;
    /** It came down there, among the commas and under the notes of the system above (phrase-signs.ts `placeSign`). */
    low: boolean;
}

/** The names by hand: a label's sign moves past them, or has them moved (`moveName`). */
export function phraseNames(): WrittenName[] {
    return [...document.querySelectorAll<HTMLElement>("body > .phrase-sign.name")].flatMap((name) => boxesOf([name]).map((box) => {
        const low = name.dataset.low !== undefined;
        const ink = low ? inkOf(name) : { top: 0, bottom: box.bottom - box.top };
        return { name, box, ink: { ...box, top: box.top + ink.top, bottom: box.top + ink.bottom }, low };
    }));
}

/** The commas and the parts' strokes now, in the document's pixels: they stand under the kit's row of numbers. */
export function phraseStrokeBoxes(): Rect[] {
    return boxesOf(document.querySelectorAll("body > .phrase-sign:is(.comma, .part)"));
}

/**
 * Puts a name that lies at `box` where a label's icon leaves it room (page-labels.ts): at `now`, cut to its width, or
 * away for null; its number's touch target ends at `right` then, no less than `least` wide. Writes only, so the page is
 * not laid out again for it.
 */
export function moveName({ name, box }: Pick<WrittenName, "name" | "box">, now: Rect | null, right: number, least: number): void {
    const target = document.querySelector<HTMLElement>(`body > button.phrase-mark[data-phrase="${name.dataset.phrase}"]:not([data-part])`);
    if (target !== null) {
        target.style.width = `${Math.max(least, Math.min(Number.parseFloat(target.style.width), right - Number.parseFloat(target.style.left)))}px`;
    }
    if (now === null) {
        name.remove();
        return;
    }
    moveTo(name, now.left, now.top);
    if (now.right - now.left < box.right - box.left) {
        cutTo(name, now.right - now.left);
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

/** Every sign over the pages, and with the tool the boundaries' lines; the targets last, shared where they are close. */
function draw(): void {
    clear();
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    const measures = sizes();
    const around: Surroundings = { printed: new Map(), written: [] };
    const targets: Target[] = [];
    // Three passes, so the page is laid out once for all the signs and not once for each (docs/performance.md, a tap
    // answers within 100 ms): every sign is made, then all are measured with what is printed round them, then moved.
    const made: Made[] = [];
    const ends = signEnds(geometry, measures);
    for (const phrase of shown.phrases) {
        const parts = partsShown(phrase);
        made.push(...makeNumber(geometry, phrase, parts[0], measures, around, ends, targets));
        made.push(...makeLetters(geometry, phrase, parts.slice(1), measures, around, targets));
        drawEnds(geometry, phrase, measures);
    }
    made.push(...makeFlags(geometry, measures, around, new Set(signTicks())));
    around.written.push(...phraseStrokeBoxes());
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

/**
 * The middle of a sign's target, which starts at the kit's height over the staff, `staffTop`: the row over it is a label's
 * icon's (label-signs.ts), and a sign that came down between close systems still lies in it.
 */
function targetMiddle(staffTop: number, measures: SignSizes): number {
    return staffTop - measures.numberAbove + measures.target / 2;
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
    around: Surroundings, ends: (start: SignAnchor) => number, targets: Target[]): Made[] {
    const start = startAnchor(geometry, phrase.tick);
    if (start === null) {
        return [];
    }
    const number = sign("number", String(phrase.number));
    const letter = first === undefined ? null : sign("letter", first.letter);
    const flag = flagOf(phrase.tick);
    const name = phrase.name ? sign("name", phrase.name) : null;
    if (name !== null) {
        name.dataset.phrase = String(phrase.number);
    }
    return [() => {
        const ink = { number: number.offsetWidth, letter: letter?.offsetWidth ?? 0, flag: flag?.offsetWidth ?? 0, name: name?.offsetWidth ?? 0, height: number.offsetHeight, nameHeight: name?.offsetHeight ?? 0 };
        const letterHeight = letter?.offsetHeight ?? 0;
        const flagHeight = flag?.offsetHeight ?? 0;
        const placed = placeSign(start, ink, printedOn(start.bar, around.printed), measures, ends(start), closeSystems(geometry, start.bar, around, number, name));
        const middle = placed.top + ink.height / 2;
        const press = targetMiddle(start.staffTop, measures);
        return () => {
            moveTo(number, placed.number, placed.top);
            // The number's target takes its name too, as on the canvas.
            const wide = letter === null ? placed.right - placed.number : ink.number;
            targets.push({ rect: targetOver(placed.number, wide, press, measures.target), system: start.system, label: phrase.label, phrase: phrase.number });
            if (letter !== null && first !== undefined) {
                const left = placed.letter ?? placed.number;
                moveTo(letter, left, middle - letterHeight / 2);
                targets.push({ rect: targetOver(left, ink.letter, press, measures.target), system: start.system, label: first.label, phrase: phrase.number, part: first.index });
            }
            putFlag(flag, placed.flag, middle, flagHeight);
            if (name !== null && placed.name !== null) {
                moveTo(name, placed.name, middle - ink.nameHeight / 2);
                if (placed.top > start.staffTop - measures.numberAbove) {
                    name.dataset.low = "";
                }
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
function makeLetters(geometry: ScoreGeometry, phrase: PagePhraseMark, parts: PagePhrasePart[], measures: SignSizes,
    around: Surroundings, targets: Target[]): Made[] {
    const made: Made[] = [];
    for (const part of parts) {
        const at = startAnchor(geometry, part.tick);
        if (at === null) {
            continue;
        }
        const letter = sign("letter", part.letter);
        const flag = flagOf(part.tick);
        made.push(() => {
            const ink = { number: letter.offsetWidth, letter: 0, flag: flag?.offsetWidth ?? 0, name: 0, height: letter.offsetHeight, nameHeight: 0 };
            const placed = placeSign(at, ink, printedOn(at.bar, around.printed), measures, at.limit, closeSystems(geometry, at.bar, around, letter, null));
            const flagHeight = flag?.offsetHeight ?? 0;
            return () => {
                moveTo(letter, placed.number, placed.top);
                putFlag(flag, placed.flag, placed.top + ink.height / 2, flagHeight);
                targets.push({ rect: targetOver(placed.number, ink.number, targetMiddle(at.staffTop, measures), measures.target), system: at.system, label: part.label, phrase: phrase.number, part: part.index });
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
