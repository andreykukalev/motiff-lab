// Taps on the iPad's score page, and who may make them. Who selects, taps or writes with a finger or the Pencil is
// Swift's (`input`, InputRules.swift, #479 item 18), under the bar's mode (`mode`) and its Pen (`pen`). A tap on a mark over
// the bars names it to Swift (a Check flag, a version's label, a margin note, a bookmark, a phrase's number or a part's
// letter, a guitar version's chord name); a tap on the music
// names its bar, or under the modes puts the playhead on the beat under it, but outside Select a guitar version's tablature
// note names the note (v1.9 и-3), and a notehead names its note while Swift asks for them, for the fingers' 1–5 row;
// a tap never plays (#338).
import { beatUnder, modeOf } from "../score-modes.js";
import { ScoreBeats } from "../selection-beats.js";
import type { ScoreBar } from "../score-geometry.js";
import type { PageCommands } from "../page-contract.js";
import { BLACK_CLASS } from "../playheads.js";
import { byKit, documentPoint, post, state, tapRules } from "./page-state.js";
import { places, selection } from "./page-selection.js";
import { colouring } from "./page-colouring.js";
import { cursorPlace, grabs, press } from "./page-playheads.js";
import { cardGrabs, cardOwner, cardTapped } from "./page-card.js";
import { phraseToolTap } from "./page-phrase-tool.js";
import { followMark, windowPoint } from "./page-mark-place.js";
import { paperTap, sheetOwner, shortPress } from "./page-sheet.js";
import { chordNameAt, chordNameElement, tabNoteAt } from "./page-guitar.js";
import { fingerNoteAt } from "./page-fingering.js";
import { tapOnDiffer } from "./page-differs.js";
import { tapOnDoubt } from "./page-doubts.js";
import { tapOnUnread } from "./page-unread.js";

/** How far above or below a bar's staves a tap still lands on that bar, in pixels. */
const BAR_REACH = 24;

/** The kind of pointer that pressed last ("touch" for a finger, "pen" for the Pencil), for the tap that follows. */
let lastPointer = "touch";

/** The piece's beats as the selection reads them, for a tap to find the beat under it (version 0.5). */
const scoreBeats = new ScoreBeats({ beats: () => state.beats, tickX: (tick) => state.geometry?.playhead(tick, (id) => state.timeline?.onsetOf(id))?.x });

function note(what: string): void {
    document.title = `${document.title},${what}`.slice(-700);
}

/** Listens for every press first: which kind of pointer the tap that follows comes from, whether it was short, and that its click is no drag's. */
export function listenPointerKind(): void {
    shortPress.follow(document);
    for (const kind of ["pointerdown", "pointerup", "pointercancel", "mousedown", "mouseup", "touchstart", "touchend", "click"]) {
        document.addEventListener(kind, (event) => {
            const e = event as PointerEvent;
            note(`${kind}/${e.pointerType}/${e.pointerId}/${e.isPrimary}/${(e.target as Element | null)?.tagName}/${Math.round(e.clientX)}.${Math.round(e.clientY)}/${Math.round(e.timeStamp)}/${shortPress.wasTap()}`);
        }, true);
    }
    document.addEventListener("pointerdown", (event) => {
        lastPointer = event.pointerType;
        grabs.pressed();
        cardGrabs.pressed();
    }, true);
}

/**
 * The mode the bar chose (version 0.5, once the experiment Two playheads and modes): "navigate", "select" or "pen";
 * none keeps the score as before.
 */
export function mode({ name }: Parameters<PageCommands["mode"]>[0]): void {
    state.mode = modeOf(name);
    if (state.mode === null) {
        delete document.body.dataset.mode;
    } else {
        document.body.dataset.mode = state.mode;
    }
    press.cancel();
    selection.place();
}

/**
 * Who does what on the score (#479 item 18, InputRules.swift): for "touch" (a finger) and "pen" (the Pencil), how a press
 * starts a selection ("now", "longPress" or "none") and whether a tap acts on the page. Before Swift sends them, the
 * rules before: the Pen on, nothing but writing.
 */
export function input(rules: Parameters<PageCommands["input"]>[0]): void {
    state.input = rules ?? null;
    press.cancel();
    selection.place();
    // The rules say whether the place's edges show their rings (`placeHandles`): the edges are drawn again.
    places.decorate();
}

/** While the bar's Pen is on, a finger writes: it neither selects nor taps. */
export function pen(on: boolean): void {
    state.pen = Boolean(on);
}

/** Whether the tap just made acts on the page: not by a pointer that writes. */
function tapActs(): boolean {
    const rule = tapRules(lastPointer);
    return rule === undefined ? !state.pen : rule.tap;
}

/**
 * A tap under the modes never changes the selection: it places the playhead on the beat under it, or puts the sheet away
 * off the bars. Notes are edited only in the roll (#479 item 23). The Pen only writes.
 */
function tapUnderModes(event: MouseEvent): void {
    const geometry = state.geometry;
    // In the Pen a tap by a finger that does not write places the playhead, as in Navigate (#479 item 18).
    if (geometry === null || (state.mode === "pen" && state.input === null)) {
        return;
    }
    const { x, y } = documentPoint(event);
    const beat = beatUnder(geometry, scoreBeats, x, y);
    post(beat === undefined ? { blank: true } : { place: { start: beat.start, end: beat.end } });
}

/**
 * A tap by the kit's gestures (kit rules, «Скрыть панели»; ../sheet-taps.ts): on the notes, the chosen place and the
 * cursor it puts the cursor on the beat under it; a short one on the empty paper goes to Swift (`blank`), which hides the
 * panels round the notes or brings them back; in a narrow gap between two systems it does nothing. It never turns the page.
 */
function tapOnSheet(event: MouseEvent): void {
    const point = documentPoint(event);
    const owner = sheetOwner(point, cursorPlace());
    note(`owner:${owner}/${shortPress.wasTap()}`);
    if (paperTap(owner)) {
        return;
    }
    const lines = scoreBeats.lines();
    if (owner !== "notes" || state.geometry === null || lines === null) {
        return;
    }
    const beat = scoreBeats.near(state.geometry, lines, point.x, point.y);
    if (beat !== undefined) {
        post({ place: { start: beat.start, end: beat.end } });
    }
}

/**
 * The bar under a tap, found from where the bars are engraved rather than from the SVG element under the finger, so a tap on
 * the white between the staff lines lands on its bar as a tap on a note does (#338).
 */
function barUnder(event: MouseEvent): ScoreBar | undefined {
    const geometry = state.geometry;
    if (!geometry) {
        return undefined;
    }
    const { x, y } = documentPoint(event);
    // The staves, widened to the notes above and below them (ledger lines) and a finger's reach round both.
    return geometry.bars.find((bar) => x >= bar.left && x < bar.right
        && y >= Math.min(bar.top, bar.ink.top) - BAR_REACH && y <= Math.max(bar.bottom, bar.ink.bottom) + BAR_REACH);
}

/**
 * A guitar version's chord name tapped, a mark over the bars in any mode (v1.9 и-3): its place among the answer's chords
 * goes to Swift with where it is, and is followed.
 */
function tapOnChordName(target: Element | null): boolean {
    const chord = chordNameAt(target);
    if (chord === null) {
        return false;
    }
    const place = windowPoint(chord.element.getBoundingClientRect());
    post({ chordName: chord.index, ...place });
    followMark(chord.element, () => chordNameElement(chord.index), place);
    return true;
}

/**
 * A tap on a mark over the bars names it to Swift: a version's label, a margin note, a bookmark, a phrase's
 * number or a part's letter, which Swift selects, or the sign of a place's labels, whose menu Swift opens.
 */
function tapOnMark(target: Element | null): boolean {
    const phrase = target?.closest<HTMLElement>(".phrase-mark");
    if (phrase) {
        const number = Number(phrase.dataset.phrase);
        post(phrase.dataset.part === undefined ? { phraseMark: number } : { partMark: { phrase: number, part: Number(phrase.dataset.part) } });
        return true;
    }
    const label = target?.closest<HTMLElement>(".label-mark");
    if (label) {
        // Its menu opens beside the sign (Swift lays it there), so the sign's width goes with its place.
        const box = label.getBoundingClientRect();
        const place = windowPoint(box);
        const right = place.left + box.width * (window.visualViewport?.scale ?? 1);
        post({ labelMark: { onset: Number(label.dataset.onset), end: Number(label.dataset.end), ...place, right } });
        return true;
    }
    const version = target?.closest<HTMLElement>(".perf-marker");
    if (version) {
        const place = windowPoint(version.getBoundingClientRect());
        // A draft's приём number or seam diamond (v1.1), or an anchor's mark (v1.2), says which it is.
        const technique = version.dataset.technique === undefined ? {} : { technique: version.dataset.technique };
        const seam = version.dataset.seam === undefined ? {} : { seam: version.dataset.seam };
        const anchor = version.dataset.anchor === undefined ? {} : { anchor: version.dataset.anchor };
        post({ performanceBar: Number(version.dataset.bar), ...place, ...technique, ...seam, ...anchor });
        // Its card opens under it, and stays there as the page scrolls or is laid out again (r-1).
        followMark(version, () => sameMarker(version.dataset), place);
        return true;
    }
    const marker = target?.closest<HTMLElement>(".marker");
    if (marker) {
        post({ noteMarker: marker.dataset.note });
        return true;
    }
    const bookmark = target?.closest<HTMLElement>(".bmb");
    if (bookmark) {
        post({ bookmark: bookmark.dataset.bookmark });
        return true;
    }
    return false;
}

/** A guitar version's tablature note tapped: the piece's note it stands for goes to Swift with where it is, and is followed. */
function tapOnTabNote(target: Element): boolean {
    const note = tabNoteAt(target);
    if (note === null) {
        return false;
    }
    const place = windowPoint(note.element.getBoundingClientRect());
    post({ tabNote: note.id, ...place });
    const engraved = note.element.id;
    followMark(note.element, () => document.getElementById(engraved), place);
    return true;
}

/**
 * A tap on or beside a notehead while the page takes them (`fingering`, by a pointer that does not write): the note goes
 * to Swift with where the head is, for the 1–5 row, and is followed.
 */
function tapOnFinger(event: MouseEvent): boolean {
    const { x, y } = documentPoint(event);
    const tapped = fingerNoteAt(x, y);
    if (tapped === null) {
        return false;
    }
    const place = windowPoint(tapped.element.getBoundingClientRect());
    post({ finger: tapped.id, ...place });
    const engraved = tapped.element.id;
    followMark(tapped.element, () => document.getElementById(engraved), place);
    return true;
}

/** The label, number, diamond or anchor mark over a bar with these keys, as the page draws it now; null when it is gone. */
function sameMarker({ bar, technique, seam, anchor }: DOMStringMap): Element | null {
    const key = (name: string, value: string | undefined) => (value === undefined ? `:not([data-${name}])` : `[data-${name}="${CSS.escape(value)}"]`);
    return document.querySelector(`.perf-marker${key("bar", bar)}${key("technique", technique)}${key("seam", seam)}${key("anchor", anchor)}`);
}

/**
 * What a click is on. The click that ends a drag of a playhead is no tap (undefined), wherever it lands (E-pagecursor-9).
 * The black playhead's line takes a press down a strip a fingertip wide (E-shelf-5): a tap on the strip is a tap on what
 * lies beneath it, as if the line were not there.
 */
function tapTarget(event: MouseEvent): Element | null | undefined {
    if (grabs.swallowsClick() || cardGrabs.swallowsClick()) {
        return undefined;
    }
    const target = event.target instanceof Element ? event.target : null;
    const line = target?.closest(`.${BLACK_CLASS}`);
    if (line === null || line === undefined) {
        return target;
    }
    return document.elementsFromPoint(event.clientX, event.clientY).find((element) => !line.contains(element)) ?? null;
}

/** A tap in «Крупно»: the paper round the card's bars is the panels', as the pages' is (canvas BP-06), the notes the card's. */
function tapInLarge(event: MouseEvent, target: Element): void {
    const owner = byKit(lastPointer) ? cardOwner(event) : "notes";
    if (!paperTap(owner) && owner === "notes" && target.closest(".card-score") !== null) {
        cardTapped(event);
    }
}

/**
 * Listens for a tap on the score: a tap anywhere in a bar, on a note or between them, names that bar to Swift, which
 * selects it when nothing is selected. A tap never plays (#338): the music starts only with Play or Loop.
 */
export function listenTaps(): void {
    document.body.addEventListener("click", (event) => {
        const target = tapTarget(event);
        if (target === undefined) {
            return;
        }
        if (target?.closest("#focus")) {
            tapInLarge(event, target);
            return;
        }
        // The pencil's boundary tool takes every tap on the sheet while it is on (canvas B-17).
        if (phraseToolTap(event, target, barUnder(event))) {
            return;
        }
        if (tapOnChordName(target) || tapOnMark(target) || tapOnDiffer(target) || tapOnDoubt(target) || tapOnUnread(target)) {
            return;
        }
        // A press on a grip is the grip's, a tap on it included: it never places the playhead or selects a bar.
        // The release of a long press that put the playhead is no tap on a beat (#543 3.1).
        const pressed = press.swallowsClick();
        const placed = places.swallowsClick();
        const painted = colouring.swallowsClick();
        note(`body:${pressed}/${placed}/${painted}/${tapActs()}/${lastPointer}`);
        if (pressed || placed || painted || !tapActs() || target === null || target.closest(".sel-handle, .grip")) {
            return;
        }
        // A guitar version's tablature note names the note, its card opening at it (v1.9 и-3, E-guitar-20); in Select a
        // press picks it into the selection as any note.
        if (state.mode !== "select" && tapOnTabNote(target)) {
            return;
        }
        // A notehead while the fingers' tool is on or a finger is being pinned: its note, for the 1–5 row.
        if (tapOnFinger(event)) {
            return;
        }
        if (byKit(lastPointer)) {
            tapOnSheet(event);
            return;
        }
        if (state.mode !== null) {
            tapUnderModes(event);
            return;
        }
        const bar = barUnder(event);
        post(bar ? { bar: { start: bar.tick, end: bar.end } } : { blank: true });
    });
}
