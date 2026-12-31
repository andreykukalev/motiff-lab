// The marks at noteheads on the iPad's score page (2.0 stage 3; ../head-marks.ts): the musician's own fingers and a
// suggestion's digits (page-fingering.ts) and the names of the notes (page-reading.ts), each a layer its owner
// sets whole. They are drawn over the pages from the score's geometry and engrave nothing again (docs/performance.md; ADR
// 0039, the note of 22 Dec 2026); placed again whenever the pages move or the phrases' signs are drawn, and as notes close
// or open (page-closed.ts): a closed note's mark would tell the note. The musician's own go first (`placeOwnDigits`), the
// phrases' signs and the labels keep clear of them, and the app's keep clear of all that (`placeMarks`; issue #1256;
// page-phrases.ts `placePhrases` runs them in this order). The notehead the fingers' tool waits a digit for is ringed
// here too (`showHeadPick`).
import { type HeadMark, type PlacedHeadMark, placeHeadMarks } from "../head-marks.js";
import { type MarkDrawn, type MarkRoom, homeBox, settleHeadMarks } from "../head-mark-room.js";
import type { Rect } from "../page-reader.js";
import { overlayMark } from "../playheads.js";
import type { ScoreBar, ScoreGeometry, ScoreNote } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { helpSize, ownDigitSize } from "./page-help-type.js";
import { state } from "./page-state.js";
import { isClosed } from "./page-closed-state.js";
import { boxesOf, pageOf, printedOn, roomRound, stavesOn } from "./page-phrase-places.js";
import { placePhrases } from "./page-phrases.js";

/** The class of every mark at a notehead (Web/score.css); its kind is a second class. */
const MARK = "head-mark";

/** The class of the ring round the notehead picked for a digit (Web/score.css). */
const PICK = "head-pick";

/** Each layer's marks, as its owner last set them. */
const layers = new Map<string, readonly HeadMark[]>();

/** The note whose head is ringed; null for none. */
let picked: string | null = null;

/** The notehead of the note `id` is ringed, the one ringed before no longer; null rings none. */
export function showHeadPick(id: string | null): void {
    picked = id;
    placeHeadPick();
}

/** The marks of the layer `name` are `marks` now, and are drawn, with the signs that keep clear of them. */
export function showHeadMarks(name: string, marks: readonly HeadMark[]): void {
    const had = layers.get(name) ?? [];
    layers.set(name, marks);
    // Swift tells the marks after every render and as a note is picked, mostly the same ones, which the layout has placed.
    if (JSON.stringify(marks) !== JSON.stringify(had)) {
        placePhrases();
    }
}

/** The musician's own digits where the notes are now; a note not engraved or closed now has none. */
export function placeOwnDigits(): void {
    for (const each of drawAnew(true)) {
        lay(each.element, homeBox(each));
    }
}

/** The app's marks where the notes are now, clear of each other and of what is printed and written round them; as `placeOwnDigits` else. */
export function placeMarks(): void {
    const geometry = state.geometry;
    const drawn = drawAnew(false);
    if (geometry === null || drawn.length === 0) {
        return;
    }
    const roomOf = roomsOf(geometry);
    const boxes = settleHeadMarks(drawn.map((one) => ({ ...one, room: roomOf(one.head) })), measure("measure-help-clear"));
    drawn.forEach(({ element }, index) => {
        const box = boxes[index];
        if (box === null) {
            element.remove();
        } else {
            lay(element, box);
        }
    });
}

/** The boxes of the marks drawn at a system's notes now: the system is shown whole with them (page-whole-line.ts). */
export function headMarkBoxes(system: number): Rect[] {
    return boxesOf(document.querySelectorAll(`body > .${MARK}[data-system="${system}"]`));
}

/** The digits drawn, each with its note and its box in the document's pixels: a touch of one means its note. */
export function digitBoxes(): (Rect & { id: string })[] {
    return [...document.querySelectorAll<HTMLElement>(`body > .${MARK}:is(.own, .suggested)`)]
        .flatMap((digit) => boxesOf([digit]).map((box) => ({ ...box, id: digit.dataset.note ?? "" })));
}

function measure(name: string): number {
    return Number.parseFloat(token(`polka-${name}`)) || 0;
}

/** A mark drawn, not yet in its place, with its size and its notehead. */
interface Drawn extends MarkDrawn {
    element: HTMLElement;
    head: ScoreNote;
}

/** The musician's `own` digits, or the app's marks, drawn anew: all made before any is measured (docs/performance.md). */
function drawAnew(own: boolean): Drawn[] {
    for (const old of document.querySelectorAll(`body > .${MARK}${own ? ".own" : ":not(.own)"}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    const marks = [...layers.values()].flat().filter((mark) => !isClosed(mark.id));
    if (geometry === null || marks.length === 0) {
        return [];
    }
    const onsets = new Map(state.timeline?.spans.map((span) => [span.id, span.onset]));
    const sizeAt = new Map<number, number>();
    // Both are placed together: the app's marks stand beyond the musician's own at the same notes.
    const made = placeHeadMarks(marks, geometry.notes, geometry.bars, (id) => onsets.get(id), measure("measure-help-clear")).filter((mark) => (mark.kind === "own") === own).flatMap((mark) => {
        const head = geometry.note(mark.id);
        return head === undefined ? [] : [{ mark, head, element: elementOf(mark, head, geometry.bars[head.bar], sizeAt) }];
    });
    return made.map((each) => {
        const { width, height } = each.element.getBoundingClientRect();
        const sign = each.mark.kind === "name" ? each.element.querySelector("span")?.getBoundingClientRect().width ?? 0 : 0;
        return { ...each, width, height, middle: (width - sign) / 2 };
    });
}

/** A mark made and on the page, not yet in its place, as large as the notes of its bar (`sizeAt`, by staff space, once each in a drawing). */
function elementOf(mark: PlacedHeadMark, head: ScoreNote, bar: ScoreBar, sizeAt: Map<number, number>): HTMLElement {
    const element = overlayMark(`${MARK} ${mark.kind}`);
    const sign = mark.kind === "name" ? /[♯♭]+$/.exec(mark.text)?.[0] : undefined;
    element.textContent = sign === undefined ? mark.text : mark.text.slice(0, -sign.length);
    if (sign !== undefined) {
        const hanging = document.createElement("span");
        hanging.textContent = sign;
        element.append(hanging);
    }
    const space = bar.staves.find((staff) => staff.n === head.staff)?.space ?? 0;
    const size = sizeAt.get(space) ?? (mark.kind === "own" ? ownDigitSize(space) : helpSize(space));
    sizeAt.set(space, size);
    element.style.fontSize = `${size}px`;
    element.dataset.note = mark.id;
    element.dataset.system = String(bar.system);
    element.hidden = false;
    document.body.append(element);
    return element;
}

function lay(element: HTMLElement, box: Rect): void {
    element.style.left = `${box.left}px`;
    element.style.top = `${box.top}px`;
}

/** The ring round the notehead picked for a digit where it is now; none where it is not engraved or is closed. */
export function placeHeadPick(): void {
    document.querySelector(`body > .${PICK}`)?.remove();
    const head = picked === null || isClosed(picked) ? undefined : state.geometry?.note(picked);
    if (head === undefined) {
        return;
    }
    const ring = overlayMark(PICK);
    lay(ring, head);
    ring.style.width = `${head.right - head.left}px`;
    ring.style.height = `${head.bottom - head.top}px`;
    ring.hidden = false;
    document.body.append(ring);
}

/** The count's marks by the system they stand over: a mark at a note is near those of its own system and of the next. */
function countBoxes(): Map<number, Rect[]> {
    const boxes = new Map<number, Rect[]>();
    for (const mark of document.querySelectorAll<HTMLElement>("body > .count-mark")) {
        const system = Number(mark.dataset.system);
        const there = boxes.get(system) ?? [];
        there.push(...boxesOf([mark]));
        boxes.set(system, there);
    }
    return boxes;
}

/** What is round the staff a note is on, read once for each system that has marks. */
function roomsOf(geometry: ScoreGeometry): (head: ScoreNote) => MarkRoom {
    const seen = new Map<number, Rect[]>();
    const rooms = new Map<number, Omit<MarkRoom, "staff">>();
    const written = boxesOf(document.querySelectorAll("body > :is(.phrase-sign, .label-sign, .try-plate)"));
    const counts = countBoxes();
    return (head) => {
        const bar = geometry.bars[head.bar];
        let room = rooms.get(bar.system);
        if (room === undefined) {
            const { printed, ceiling, floor } = roomRound(geometry, bar, seen);
            const around = [...printedOn(bar, seen), ...stavesOn(geometry, bar.system), ...printed, ...written, ...counts.get(bar.system) ?? [], ...counts.get(bar.system + 1) ?? []];
            room = { ceiling, floor, around, page: pageOf(bar) ?? { left: -Infinity, right: Infinity } };
            rooms.set(bar.system, room);
        }
        return { ...room, staff: bar.staves.find((staff) => staff.n === head.staff) ?? bar };
    };
}
