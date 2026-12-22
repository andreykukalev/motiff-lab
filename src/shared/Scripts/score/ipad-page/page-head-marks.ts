// The marks at noteheads on the iPad's score page (2.0 stage 3; ../head-marks.ts): the musician's own fingers and a
// suggestion's digits (page-fingering.ts) and the names of the reference notes (page-reading.ts), each a layer its owner
// sets whole. They are drawn over the pages from the score's geometry, which the page read when it showed them, so placing
// them reads nothing from the engraving and engraves nothing again (docs/performance.md; ADR 0039, the note of 22 Dec
// 2026); placed again whenever the pages move (page-layout.ts) and as notes close or open (page-closed.ts): a closed
// note's mark would tell the note. The notehead the fingers' tool waits a digit for is ringed here too (`showHeadPick`).
import { type HeadMark, placeHeadMarks } from "../head-marks.js";
import { overlayMark } from "../playheads.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { isClosed } from "./page-closed.js";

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
    placeMarks();
}

/** The marks of the layer `name` are `marks` now, and are drawn. */
export function showHeadMarks(name: string, marks: readonly HeadMark[]): void {
    layers.set(name, marks);
    placeMarks();
}

/** Every layer's marks where the notes are now; a note not engraved or closed now has none. */
export function placeMarks(): void {
    for (const old of document.querySelectorAll(`body > :is(.${MARK}, .${PICK})`)) {
        old.remove();
    }
    const geometry = state.geometry;
    const marks = [...layers.values()].flat().filter((mark) => !isClosed(mark.id));
    if (geometry === null) {
        return;
    }
    const head = picked === null || isClosed(picked) ? undefined : geometry.note(picked);
    if (head !== undefined) {
        const ring = overlayMark(PICK);
        ring.style.left = `${head.left}px`;
        ring.style.top = `${head.top}px`;
        ring.style.width = `${head.right - head.left}px`;
        ring.style.height = `${head.bottom - head.top}px`;
        ring.hidden = false;
        document.body.append(ring);
    }
    const onsets = new Map(state.timeline?.spans.map((span) => [span.id, span.onset]));
    const measure = (name: string) => parseFloat(token(`polka-measure-hand-digit-${name}`));
    const rule = { beside: measure("beside"), room: measure("room"), clear: measure("clear") };
    for (const mark of placeHeadMarks(marks, geometry.notes, geometry.bars, (id) => onsets.get(id), rule)) {
        const element = overlayMark(`${MARK} ${mark.kind}`);
        element.textContent = mark.text;
        element.dataset.note = mark.id;
        element.dataset.at = mark.at;
        element.toggleAttribute("data-differ", mark.differ === true);
        element.style.setProperty("--row", String(mark.row));
        element.style.left = `${mark.x}px`;
        element.style.top = `${mark.y}px`;
        element.hidden = false;
        document.body.append(element);
    }
}
