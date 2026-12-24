// Closed notes on an engraved page (v1.18 «Сначала сам», plan item 2): which parts of Verovio's SVG hide in the stretch the
// player closed, so its notes vanish and the staves, clefs, key and time signatures, barlines, bar numbers and tempo marks
// stay; the page keeps its shape (score.css `.closed` is `visibility: hidden`: nothing is laid out again). It marks the
// SVG's own elements, as Verovio writes them from music-core's MEI: a note is `g.note` by the piece's note id with its head,
// accidental, dots, articulation and stem (and flag); a chord `g.chord` with its stem; beams, tuplets and rests in the
// staff's layers; ledger lines one dash each, drawn per staff, not per note; slurs, ties, dynamics, hairpins, pedal and
// fermatas after the staves of their bar, with no link to their notes. Where the heads and the staves are is the page's
// reading of the same SVG (page-reader.ts `PageGeometry`), never read here again. Which notes are closed is not decided
// here (Swift's ClosedNotes); the sounding notes and the rings are the page's (ipad-page/page-closed.ts).
import { cutBar, openSpans } from "./closed-beams.js";
import { FING, apply, placedMatrix, type PageGeometry } from "./page-reader.js";
import { numbers, type Matrix } from "./svg-parse.js";

/** What the rule reads and marks of an engraved element: a DOM element has it all; a test's parsed SVG too. */
export interface EngravedElement {
    readonly id: string;
    readonly tagName: string;
    readonly children: ArrayLike<EngravedElement>;
    getAttribute(name: string): string | null;
    setAttribute(name: string, value: string): void;
    removeAttribute(name: string): void;
    readonly classList: { contains(token: string): boolean; toggle(token: string, force?: boolean): boolean };
}

/** An engraved page: its SVG, and where its heads and staves are (page-reader.ts, read from the same SVG). */
export interface EngravedPage {
    svg: EngravedElement;
    read: PageGeometry;
}

/** The stretch closed: which engraved notes hide, which notes and rests start in it. */
export interface ClosedStretch {
    /** Whether an engraved note (by its id) is closed. */
    hides(id: string): boolean;
    /** Whether an engraved note or rest (by its id) starts inside the stretch. */
    within(id: string): boolean;
}

/** The class of a part hidden (score.css). */
export const CLOSED = "closed";

/** Marks after the staves that belong to a note: hidden with the note nearest their start. */
const ON_NOTES = ["slur", "tie", "arpeg", "trill", "mordent", "turn", "gliss"];
/** Marks after the staves placed by the beat on a staff: hidden where that staff's note nearest them is (E-closed-3). */
const ON_STAVES = ["dynam", "dir", "hairpin", "fermata", "pedal", "harm", "octave"];

interface Point {
    x: number;
    y: number;
}

interface Head extends Point {
    hidden: boolean;
    within: boolean;
}

interface Staff {
    top: number;
    bottom: number;
    heads: Head[];
    rests: EngravedElement[];
    /** Each ledger line's dash with the x of its ends on the page. */
    ledgers: { element: EngravedElement; xs: number[] }[];
}

interface Bar {
    element: EngravedElement;
    staves: Staff[];
    /** The marks after the staves, each with the point it starts at on the page. */
    marks: { element: EngravedElement; start: Point | null }[];
}

/**
 * Marks the closed stretch on `pages`: every part that may hide gets `CLOSED` or loses it, so a call with another
 * stretch, or none, leaves no part of the one before. Returns how many engraved notes are hidden.
 */
export function closeNotes(pages: readonly EngravedPage[], stretch: ClosedStretch | null): number {
    const bars = pages.flatMap((page) => barsOf(page).map(({ element, matrix }) => readBar(element, matrix, page.read, stretch)));
    const counts = staffCounts(bars);
    for (const bar of bars) {
        markBar(bar, stretch, counts);
    }
    return bars.reduce((sum, bar) => sum + bar.staves.reduce((inBar, staff) => inBar + staff.heads.filter((head) => head.hidden).length, 0), 0);
}

/** The bars of a page, in order, each with the matrix that draws it on the page (in the page's units, as page-reader.ts reads them). */
function barsOf({ svg, read }: EngravedPage): { element: EngravedElement; matrix: Matrix }[] {
    const [x, y] = numbers(svg.getAttribute("viewBox") ?? "");
    const inPage = (element: EngravedElement, matrix: Matrix): { element: EngravedElement; matrix: Matrix }[] => {
        const nested = element !== svg && element.tagName.toLowerCase() === "svg";
        const fitted = nested ? { viewBox: element.getAttribute("viewBox") ?? undefined, width: read.width, height: read.height } : undefined;
        const placed = placedMatrix(matrix, element.getAttribute("transform") ?? undefined, fitted);
        return element.classList.contains("measure") ? [{ element, matrix: placed }] : childrenOf(element).flatMap((child) => inPage(child, placed));
    };
    return inPage(svg, [1, 0, 0, 1, -(x ?? 0), -(y ?? 0)]);
}

function childrenOf(element: EngravedElement): EngravedElement[] {
    return Array.from(element.children);
}

function hasClass(element: EngravedElement, names: readonly string[]): boolean {
    return names.some((name) => element.classList.contains(name));
}

/** Hides `element` or shows it again. */
function hide(element: EngravedElement, hidden: boolean): void {
    element.classList.toggle(CLOSED, hidden);
}

/** A bar's staves with their heads and boxes as the page read them, and the marks after them; its notes' own parts marked. */
function readBar(element: EngravedElement, matrix: Matrix, page: PageGeometry, stretch: ClosedStretch | null): Bar {
    const index = page.bars.findIndex((bar) => bar.id === element.id);
    const boxes = page.bars[index]?.staves ?? [];
    const notes = page.notes.filter((note) => note.bar === index);
    const children = childrenOf(element);
    const staves = children
        .filter((child) => child.classList.contains("staff"))
        .map((child, at) => {
            const box = boxes[at];
            const heads = notes
                .filter((note) => note.staff === box?.n)
                .map((note) => ({ x: note.cx, y: note.cy, hidden: stretch?.hides(note.id) === true, within: stretch?.within(note.id) === true }));
            const staff: Staff = { top: box?.top ?? Number.NaN, bottom: box?.bottom ?? Number.NaN, heads, rests: [], ledgers: [] };
            readStaff(child, placedMatrix(matrix, child.getAttribute("transform") ?? undefined), staff, stretch);
            return staff;
        });
    const marks = children
        .filter((child) => child.classList.contains("fing") || hasClass(child, ON_NOTES) || hasClass(child, ON_STAVES))
        .map((child) => ({ element: child, start: leftmost(pointsOf(child, matrix)) }));
    return { element, staves, marks };
}

/** A staff's ledger lines and rests; each note's parts marked. */
function readStaff(element: EngravedElement, matrix: Matrix, staff: Staff, stretch: ClosedStretch | null): void {
    for (const child of childrenOf(element)) {
        if (child.classList.contains("ledgerLines")) {
            const lines = placedMatrix(matrix, child.getAttribute("transform") ?? undefined);
            staff.ledgers.push(...childrenOf(child).map((dash) => ({ element: dash, xs: pointsOf(dash, lines).map((point) => point.x) })));
        } else if (child.classList.contains("layer")) {
            readLayer(child, staff, stretch);
        }
    }
}

/** The notes, chords, beams, tuplets and rests inside `element`. */
function readLayer(element: EngravedElement, staff: Staff, stretch: ClosedStretch | null): void {
    for (const child of childrenOf(element)) {
        if (child.classList.contains("note")) {
            markNote(child, stretch?.hides(child.id) === true);
        } else if (hasClass(child, ["rest", "mRest", "multiRest"])) {
            staff.rests.push(child);
        } else if (hasClass(child, ["chord", "beam", "tuplet"])) {
            readLayer(child, staff, stretch);
            markGroup(child, allClosed(child, stretch));
            if (child.classList.contains("beam")) {
                markBeam(child, stretch);
            }
        } else {
            readLayer(child, staff, stretch);
        }
    }
}

function notesIn(element: EngravedElement): EngravedElement[] {
    return childrenOf(element).flatMap((child) => (child.classList.contains("note") ? [child] : notesIn(child)));
}

/** Whether every note in a chord, a beam or a tuplet is closed. */
function allClosed(group: EngravedElement, stretch: ClosedStretch | null): boolean {
    const notes = notesIn(group);
    return stretch !== null && notes.length > 0 && notes.every((note) => stretch.hides(note.id));
}

/** A chord's or a tuplet's own parts, hidden when every note in it is: a chord's stem, dots and articulation, a tuplet's number and bracket. */
function markGroup(group: EngravedElement, all: boolean): void {
    for (const part of childrenOf(group)) {
        if (hasClass(part, ["stem", "dots", "artic", "tupletNum", "tupletBracket"])) {
            hide(part, all);
        }
    }
}

/** A beam's bars, left only over its open notes (closed-beams.ts, E-closed-2); one with no stems to cut it at goes with its last note. */
function markBeam(beam: EngravedElement, stretch: ClosedStretch | null): void {
    const stems = stemsUnder(beam, stretch);
    const open = openSpans(stems);
    for (const part of childrenOf(beam).filter((child) => child.tagName.toLowerCase() === "polygon")) {
        hide(part, stems.length > 0 ? !cutBar(part, open) : allClosed(beam, stretch));
    }
}

/** The stems under a beam, each with its x where the beam's bars are drawn, its chord's or its note's; not those of grace notes among them. */
function stemsUnder(element: EngravedElement, stretch: ClosedStretch | null): { x: number; hidden: boolean }[] {
    return childrenOf(element).flatMap((child) => {
        const stem = hasClass(child, ["note", "chord"]) ? childrenOf(child).find((part) => part.classList.contains("stem")) : undefined;
        if (stem === undefined) {
            return child.classList.contains("graceGrp") ? [] : stemsUnder(child, stretch);
        }
        const x = childrenOf(stem).map((line) => ownNumbers(line)[0]).find((value) => value !== undefined);
        const hidden = child.classList.contains("note") ? stretch?.hides(child.id) === true : allClosed(child, stretch);
        return x === undefined ? [] : [{ x, hidden }];
    });
}

/** A note's head, accidental, dots, articulation and stem hidden or shown. */
function markNote(note: EngravedElement, hidden: boolean): void {
    for (const part of childrenOf(note)) {
        if (hasClass(part, ["notehead", "accid", "artic", "dots", "stem"])) {
            hide(part, hidden);
        }
    }
}

/** For each staff (by its place in the bar), its notes in the stretch: closed and open. */
interface StaffCount {
    closed: number;
    open: number;
}

function staffCounts(bars: readonly Bar[]): StaffCount[] {
    const counts: StaffCount[] = [];
    for (const bar of bars) {
        bar.staves.forEach((staff, index) => {
            const count = (counts[index] ??= { closed: 0, open: 0 });
            for (const head of staff.heads.filter((one) => one.within)) {
                count[head.hidden ? "closed" : "open"] += 1;
            }
        });
    }
    return counts;
}

/** A bar's rests, ledger lines and the marks after its staves. */
function markBar(bar: Bar, stretch: ClosedStretch | null, counts: readonly StaffCount[]): void {
    const open = counts.reduce((sum, count) => sum + count.open, 0);
    bar.staves.forEach((staff, index) => {
        const count = counts[index] ?? { closed: 0, open: 0 };
        // A rest in the stretch hides on a staff whose notes there are all closed; with every note closed, on any staff.
        const restsClosed = stretch !== null && count.open === 0 && (count.closed > 0 || open === 0);
        for (const rest of staff.rests) {
            hide(rest, restsClosed && stretch.within(rest.id));
        }
        for (const dash of staff.ledgers) {
            hide(dash.element, stretch !== null && ledgerClosed(dash.xs, staff.heads));
        }
    });
    for (const mark of bar.marks) {
        hide(mark.element, stretch !== null && markClosed(mark.element, mark.start, bar, stretch));
    }
}

/** A ledger line's dash hides under a closed head and over no open one (the dashes are the staff's, not the note's). */
function ledgerClosed(xs: readonly number[], heads: readonly Head[]): boolean {
    const under = heads.filter((head) => head.x >= Math.min(...xs) && head.x <= Math.max(...xs));
    return under.length > 0 && under.every((head) => head.hidden);
}

/** Whether a mark after the staves hides: a fingering digit with its note, a slur or tie with the note nearest its start, the rest by their staff. */
function markClosed(mark: EngravedElement, start: Point | null, bar: Bar, stretch: ClosedStretch): boolean {
    if (mark.classList.contains("fing")) {
        return mark.id.startsWith(FING) && stretch.hides(mark.id.slice(FING.length));
    }
    if (start === null) {
        return false;
    }
    if (hasClass(mark, ON_NOTES)) {
        return nearest(bar.staves.flatMap((staff) => staff.heads), start, true)?.hidden === true;
    }
    return closedOnStaves(bar.staves, start);
}

/**
 * A mark placed by the beat on a staff (a dynamic, a hairpin, the pedal, a fermata) hides where that staff's note nearest
 * it across is closed; one between two staves where both staves' are (E-closed-3), so a dynamic of the hands together
 * stays while one hand is open. A staff with no notes in the bar has no say.
 */
function closedOnStaves(staves: readonly Staff[], at: Point): boolean {
    const inside = staves.findIndex((staff) => at.y >= staff.top && at.y <= staff.bottom);
    const below = staves.findIndex((staff) => at.y < staff.top);
    const on = inside >= 0 ? [staves[inside]] : below === 0 ? [staves[0]] : below < 0 ? [staves[staves.length - 1]] : [staves[below - 1], staves[below]];
    const verdicts = on.flatMap((staff) => {
        const head = staff === undefined ? null : nearest(staff.heads, at, false);
        return head === null ? [] : [head.hidden];
    });
    return verdicts.length > 0 && verdicts.every(Boolean);
}

/** The head nearest a point: by distance, or across only. */
function nearest(heads: readonly Head[], at: Point, both: boolean): Head | null {
    let best: Head | null = null;
    let distance = Infinity;
    for (const head of heads) {
        const d = both ? Math.hypot(head.x - at.x, head.y - at.y) : Math.abs(head.x - at.x);
        if (d < distance) {
            best = head;
            distance = d;
        }
    }
    return best;
}

function leftmost(points: readonly Point[]): Point | null {
    return points.reduce<Point | null>((left, point) => (left === null || point.x < left.x ? point : left), null);
}

/**
 * Every point an element and its descendants are drawn at, on the page (`matrix`: where its parent draws): Verovio's
 * glyphs and texts by their origin, paths, lines and polygons by their coordinates.
 */
function pointsOf(element: EngravedElement, matrix: Matrix): Point[] {
    const placed = placedMatrix(matrix, element.getAttribute("transform") ?? undefined);
    const own = ownNumbers(element);
    const points: Point[] = [];
    for (let i = 0; i + 1 < own.length; i += 2) {
        const [x, y] = apply(placed, own[i], own[i + 1]);
        points.push({ x, y });
    }
    return [...points, ...childrenOf(element).flatMap((child) => pointsOf(child, placed))];
}

/** The coordinates an element itself is drawn at, x then y, before its transform: a glyph's and a text's origin, a path's points. */
function ownNumbers(element: EngravedElement): number[] {
    const attribute = (name: string): number[] => numbers(element.getAttribute(name) ?? "");
    switch (element.tagName.toLowerCase()) {
        case "use":
        case "text":
        case "rect":
            return [attribute("x")[0] ?? 0, attribute("y")[0] ?? 0];
        case "path":
            return attribute("d");
        case "polygon":
        case "polyline":
            return attribute("points");
        case "ellipse":
        case "circle":
            return [...attribute("cx"), ...attribute("cy")];
        default:
            return [];
    }
}
