// The signs of the musician's own phrases on the iPad's score page (kit «Полка», «Знак своей фразы» and «Части фразы»;
// canvas F-01…F-13, B-17; brief 4.3.4, 4.3.9, 4.3.11, 4.3.19), drawn over the pages, never by engraving them again:
// at each phrase's start its number by hand with its name, at its end a breath comma, at a part's boundary a short
// stroke, and on the chosen phrase alone its parts' letters (Scripts/score/phrase-signs.ts places them); and where a
// bookmark starts, of a phrase or of any other place, its flag, a sign that takes no tap (canvas NT-02). A tap on a
// number names the phrase to Swift and a tap on a letter its part (page-taps.ts posts `phraseMark` and `partMark`),
// each in a touch target of its own that the place layer leaves alone. While the pencil's boundary tool is on (`tool`)
// the numbers take no tap and the boundaries stand as lines to tap and drag (page-phrase-tool.ts). Until a boundary
// stands at the piece's end the piece is unmarked after the last one (brief 4.3.11, 4.3.18; Andrei's answer of 22.12).
// At the cursor inside a phrase the tool offers «Разделить здесь» (page-phrase-divide.ts); the names of other places stand
// between the labels and the numbers (page-place-names.ts), and the plates of the tries that stand in the piece over them all (page-tries.ts). This module takes
// the page's commands, keeps what they say (page-phrase-state.ts, written here alone) and draws the signs; where they
// stand is page-phrase-places.ts. Nothing here changes the selection or the phrases.
import type { Rect } from "../page-reader.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { PageCommands } from "../page-contract.js";
import type { PagePhraseMark } from "../page-sign-marks.js";
import { type PlacedSign, type SignAnchor, type SignSizes, splitTargets } from "../phrase-signs.js";
import { placeLabels } from "./page-labels.js";
import { placeMarks, placeOwnDigits } from "./page-head-marks.js";
import { placeChordsAmongSigns } from "./page-chords.js";
import { drawLeadBarAmongSigns } from "./page-lead-bar.js";
import { drawDoubts } from "./page-doubts.js";
import { state } from "./page-state.js";
import { type Made, button, cutTo, moveTo, sign } from "./page-phrase-elements.js";
import { flagOf, makeFlags, putFlag } from "./page-flags.js";
import { endAnchor, sizes, startAnchor, systemRight } from "./page-phrase-places.js";
import { shown, shownPlaces } from "./page-phrase-state.js";
import { drawDivide } from "./page-phrase-divide.js";
import { drawBoundaries, endDrag } from "./page-phrase-tool.js";
import { makePlaceNames } from "./page-place-names.js";
import { type SignDrawing, type SignTarget, pressOver, standOver } from "./page-sign-drawing.js";
import { measureSignRooms } from "./page-sign-room.js";
import { makeTryPlates } from "./page-tries.js";

/** The breath comma as a pencil writes it (canvas F-01): a round head and a tail down to the left, on a 13×20 grid. */
const COMMA = '<svg viewBox="0 0 13 20" aria-hidden="true"><circle cx="7.4" cy="5" r="3.3"/>'
    + '<path d="M10.4 5.6c.4 4.2-2.2 8.4-6.6 11.2" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round"/></svg>';

/** Everything this module draws on the page. */
const DRAWN = "body > .phrase-sign, body > button:is(.phrase-mark, .place-mark, .phrase-boundary)";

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
 * boundary tool is on, and `boundary` and `divide` are its words. Answers how many signs take a tap.
 */
export function phraseMarks({ phrases: given, end, tool: on, bars: numbered, boundary, divide }: Parameters<PageCommands["phraseMarks"]>[0]): number {
    shown.phrases = [...(given ?? [])].sort((a, b) => a.tick - b.tick);
    shown.pieceEnd = end ?? null;
    shown.tool = on === true;
    shown.bars = numbered ?? [];
    shown.boundaryLabel = boundary ?? "";
    shown.divideLabel = divide ?? "";
    endDrag(false);
    document.body.toggleAttribute("data-phrase-tool", shown.tool);
    placePhrases();
    return document.querySelectorAll("body > button.phrase-mark, body > button.phrase-boundary").length;
}

/**
 * Where the bookmarks start, each once whatever stands there: a flag by the number or the letter that is there, else alone; and
 * the named places, each by its name. Answers how many flags are drawn.
 */
export function bookmarks({ ticks, names }: Parameters<PageCommands["bookmarks"]>[0]): number {
    const now = new Set(ticks ?? []);
    // Told again with each drawing of the pages, which has drawn them already.
    const named = [...(names ?? [])].sort((a, b) => a.onset - b.onset || a.end - b.end);
    if (now.size !== shown.flags.size || [...now].some((tick) => !shown.flags.has(tick)) || JSON.stringify(named) !== JSON.stringify(shown.names)) {
        shown.flags = now;
        shown.names = named;
        placePhrases();
    }
    return document.querySelectorAll("body > .phrase-sign.flag").length;
}

/** The layer of the places' flags and names hidden or shown (page-marks.ts `layers`, which draws the signs again where it changed). */
export function hidePlaces(hidden: boolean): boolean {
    const changed = shown.placesHidden !== hidden;
    shown.placesHidden = hidden;
    return changed;
}

/** The phrase the selection is or is a part of (`select`): its parts' letters show, the one before loses them. */
export function showSelectedPhrase(phrase: number | undefined): void {
    const now = phrase ?? null;
    if (now !== shown.selected) {
        shown.selected = now;
        placePhrases();
    }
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

/** How far right the sign at `start` may reach, with the letters of its phrase that stand at `letters`. */
type SignEnds = (start: SignAnchor, letters: number[]) => number;

/** Every sign over the pages, and with the tool the boundaries' lines; the targets last, shared where they are close; and the room the systems need for the signs. */
function draw(): void {
    clear();
    const { geometry } = state;
    const seen = new Map<number, Rect[]>();
    const labels = placeLabels(seen);
    if (geometry === null) {
        return;
    }
    const drawing: SignDrawing = { geometry, measures: sizes(), seen, under: [...labels], signs: [] };
    const targets: SignTarget[] = [];
    // Three passes, so the page is laid out once for all the signs and not once for each (docs/performance.md, a tap
    // answers within 100 ms): every sign is made, then all are measured with what is printed round them, then moved.
    const made: Made[] = [];
    const ends = signEnds(geometry, drawing.measures);
    made.push(...makePlaceNames(drawing, (start) => ends(start, []), targets));
    for (const phrase of shown.phrases) {
        made.push(...makeNumber(drawing, phrase, ends, targets));
        made.push(...makeLetters(drawing, phrase, targets));
        drawEnds(geometry, phrase, drawing.measures);
    }
    made.push(...makeFlags(drawing, new Set(signTicks())));
    made.push(...makeTryPlates(drawing));
    for (const move of made.map((measure) => measure())) {
        move();
    }
    measureSignRooms(geometry, [...labels, ...drawing.signs], seen);
    if (shown.tool) {
        drawBoundaries(geometry, drawing.measures);
    } else {
        drawTargets(targets);
    }
    drawDivide();
}

/** The phrase whose parts' letters show: the chosen one. */
function isChosen(phrase: PagePhraseMark): boolean {
    return phrase.number === shown.selected;
}

/** The starts of a phrase's parts after the first, where a letter stands while the phrase is chosen. */
function letterTicks(phrase: PagePhraseMark): number[] {
    return (phrase.parts ?? []).slice(1).map((part) => part.tick);
}

/** Where a number or a letter stands: a bookmark that starts there has its flag by it, any other a flag alone. */
function signTicks(): number[] {
    return shown.phrases.flatMap((phrase) => [phrase.tick, ...(isChosen(phrase) ? letterTicks(phrase) : [])]);
}

/**
 * How far right a number or a place's name that starts at an anchor may reach: to the next number, flag, place's name or letter of its own
 * phrase (`letters`, where those stand that show) on its system, else to the system's right edge.
 */
function signEnds(geometry: ScoreGeometry, measures: SignSizes): SignEnds {
    const anchors = (ticks: number[]): SignAnchor[] => ticks.map((tick) => startAnchor(geometry, tick)).filter((start) => start !== null);
    const { flags, names } = shownPlaces();
    const starts = anchors([...new Set([...shown.phrases.map((phrase) => phrase.tick), ...flags, ...names.map((place) => place.onset)])]);
    return (start, letters) => {
        const after = [...starts, ...anchors(letters)].filter((other) => other.system === start.system && other.x > start.x).map((other) => other.x + measures.numberRight);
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

/** The numbers', the letters' and the names' touch targets, close ones sharing the room between them. */
function drawTargets(targets: SignTarget[]): void {
    splitTargets(targets);
    for (const target of targets) {
        const element = button(target.kind, target.rect, target.label);
        for (const [name, value] of Object.entries(target.data)) {
            element.dataset[name] = String(value);
        }
    }
}

/**
 * A phrase's number with its name, and on the chosen phrase its first part's letter right after the number. A divided phrase is
 * measured as it stands chosen and as it stands not, so that its choice moves no system (E-sign-rows-3).
 */
function makeNumber(drawing: SignDrawing, phrase: PagePhraseMark, ends: SignEnds, targets: SignTarget[]): Made[] {
    const start = startAnchor(drawing.geometry, phrase.tick);
    if (start === null) {
        return [];
    }
    const [chosen, first] = [isChosen(phrase), phrase.parts?.[0]];
    const number = sign("number", String(phrase.number));
    const letter = first === undefined ? null : sign("letter", first.letter);
    const flag = flagOf(phrase.tick);
    const name = phrase.name ? sign("name", phrase.name) : null;
    return [() => {
        const ink = { number: number.offsetWidth, letter: letter?.offsetWidth ?? 0, flag: flag?.offsetWidth ?? 0, name: name?.offsetWidth ?? 0, height: number.offsetHeight, nameHeight: name?.offsetHeight ?? 0 };
        const letterHeight = letter?.offsetHeight ?? 0;
        const flagHeight = flag?.offsetHeight ?? 0;
        const stand = (lettered: boolean): PlacedSign =>
            standOver(drawing, start, lettered ? ink : { ...ink, letter: 0 }, ends(start, lettered ? letterTicks(phrase) : []));
        const placed = stand(chosen);
        if (letter !== null) {
            stand(!chosen);
        }
        const middle = placed.top + ink.height / 2;
        const press = (left: number, width: number): Rect => pressOver(drawing, start, placed, ink.height, left, width);
        return () => {
            moveTo(number, placed.number, placed.top);
            // The number's target takes its name too, as on the canvas.
            const wide = placed.letter === null ? placed.right - placed.number : ink.number;
            targets.push({ rect: press(placed.number, wide), system: start.system, label: phrase.label, kind: "phrase-mark", data: { phrase: phrase.number } });
            if (letter !== null && first !== undefined && placed.letter !== null) {
                moveTo(letter, placed.letter, middle - letterHeight / 2);
                targets.push({ rect: press(placed.letter, ink.letter), system: start.system, label: first.label, kind: "phrase-mark", data: { phrase: phrase.number, part: first.index } });
            } else {
                letter?.remove();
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

/** The letter of each part of a divided phrase after the first where the part starts: on the chosen phrase alone, on another only measured (E-sign-rows-3). */
function makeLetters(drawing: SignDrawing, phrase: PagePhraseMark, targets: SignTarget[]): Made[] {
    const chosen = isChosen(phrase);
    const made: Made[] = [];
    for (const part of (phrase.parts ?? []).slice(1)) {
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
            if (!chosen) {
                // A bookmark's flag there stands alone (page-flags.ts).
                return () => {
                    letter.remove();
                    flag?.remove();
                };
            }
            if (flag !== null) {
                standOver(drawing, at, { ...ink, number: ink.flag, flag: 0, height: flagHeight });
            }
            return () => {
                moveTo(letter, placed.number, placed.top);
                putFlag(flag, placed.flag, placed.top + ink.height / 2, flagHeight);
                targets.push({ rect: pressOver(drawing, at, placed, ink.height, placed.number, ink.number), system: at.system, label: part.label, kind: "phrase-mark", data: { phrase: phrase.number, part: part.index } });
            };
        });
    }
    return made;
}
