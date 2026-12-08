// Closed notes on an engraved page (v1.18 «Сначала сам», plan item 2): which parts of Verovio's SVG hide in the stretch the
// player closed, so its notes vanish and the staves, clefs, key and time signatures, barlines, bar numbers and tempo marks
// stay; the page keeps its shape (score.css `.closed` is `visibility: hidden`: nothing is laid out again). It reads only
// the SVG's own elements and coordinates, as Verovio writes them from music-core's MEI: a note is `g.note` by the piece's
// note id with its head, accidental, dots, articulation and stem (and flag); a chord `g.chord` with its stem; beams,
// tuplets and rests in the staff's layers; ledger lines one dash each, drawn per staff, not per note; slurs, ties,
// dynamics, hairpins, pedal and fermatas after the staves of their bar, with no link to their notes. Which notes are closed
// is not decided here (Swift's ClosedNotes); the sounding notes and the rings are the page's (ipad-page/page-closed.ts).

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

/** The stretch closed: which engraved notes hide, which notes and rests start in it, whether the rhythm shows, the bars' label. */
export interface ClosedStretch {
    /** Whether an engraved note (by its id) is closed. */
    hides(id: string): boolean;
    /** Whether an engraved note or rest (by its id) starts inside the stretch. */
    within(id: string): boolean;
    /** The hint «Ритм»: stems, flags, beams, dots, ties, tuplets and rests back, the heads still hidden (plan default 5). */
    rhythm: boolean;
    /** What a screen reader says of a bar with closed notes («Ноты закрыты»). */
    label: string;
}

/** The class of a part hidden (score.css). */
export const CLOSED = "closed";
/** The class of a bar that holds closed notes, which carries the screen reader's label. */
export const CLOSED_BAR = "closed-bar";

/** Marks after the staves that belong to a note: hidden with the note nearest their start. */
const ON_NOTES = ["slur", "tie", "arpeg", "trill", "mordent", "turn", "gliss"];
/** Marks after the staves placed by the beat on a staff: hidden where that staff's note nearest them is (E-closed-3). */
const ON_STAVES = ["dynam", "dir", "hairpin", "fermata", "pedal", "harm", "octave"];
/** What the rhythm puts back of a note or chord: its stem (with the flag inside it) and its dots. */
const RHYTHM_PARTS = ["stem", "dots"];

/** Whether a note's or chord's part the rhythm puts back hides: its stem stays under a beam still drawn (E-closed-2). */
function rhythmPartHides(part: EngravedElement, closed: boolean, rhythm: boolean, keepStems: boolean): boolean {
    return closed && !rhythm && !(keepStems && part.classList.contains("stem"));
}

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
    ledgers: EngravedElement[];
}

interface Bar {
    element: EngravedElement;
    staves: Staff[];
    marks: EngravedElement[];
}

/**
 * Marks the closed stretch on `pages` (each a page's SVG): every part that may hide gets `CLOSED` or loses it, so a call
 * with another stretch, or none, leaves no part of the one before. Returns how many engraved notes are hidden.
 */
export function closeNotes(pages: readonly EngravedElement[], stretch: ClosedStretch | null): number {
    const bars = pages.flatMap((page) => barsOf(page).map((element) => readBar(element, stretch)));
    const counts = staffCounts(bars);
    for (const bar of bars) {
        markBar(bar, stretch, counts);
    }
    return bars.reduce((sum, bar) => sum + bar.staves.reduce((inBar, staff) => inBar + staff.heads.filter((head) => head.hidden).length, 0), 0);
}

/** The bars of a page, in order. */
function barsOf(element: EngravedElement): EngravedElement[] {
    return element.classList.contains("measure") ? [element] : childrenOf(element).flatMap(barsOf);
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

/** A bar's staves and the marks after them; its notes' own parts are marked as they are read. */
function readBar(element: EngravedElement, stretch: ClosedStretch | null): Bar {
    const children = childrenOf(element);
    const staves = children.filter((child) => child.classList.contains("staff")).map((staff) => readStaff(staff, stretch));
    const marks = children.filter((child) => child.classList.contains("fing") || hasClass(child, ON_NOTES) || hasClass(child, ON_STAVES));
    return { element, staves, marks };
}

/** A staff's lines, ledger lines, notes and rests; each note's parts marked. */
function readStaff(element: EngravedElement, stretch: ClosedStretch | null): Staff {
    const lines: number[] = [];
    const staff: Staff = { top: 0, bottom: 0, heads: [], rests: [], ledgers: [] };
    for (const child of childrenOf(element)) {
        if (child.tagName.toLowerCase() === "path") {
            lines.push(...pointsOf(child).map((point) => point.y));
        } else if (child.classList.contains("ledgerLines")) {
            staff.ledgers.push(...childrenOf(child));
        } else if (child.classList.contains("layer")) {
            readLayer(child, staff, stretch, false);
        }
    }
    staff.top = Math.min(...lines);
    staff.bottom = Math.max(...lines);
    return staff;
}

/**
 * The notes, chords, beams, tuplets and rests inside `element`. `keepStems`: the notes are under a beam that stays drawn
 * because some of its notes are open, so their stems stay with it rather than hang from nothing (E-closed-2).
 */
function readLayer(element: EngravedElement, staff: Staff, stretch: ClosedStretch | null, keepStems: boolean): void {
    for (const child of childrenOf(element)) {
        if (child.classList.contains("note")) {
            staff.heads.push(readNote(child, stretch, keepStems));
        } else if (hasClass(child, ["rest", "mRest", "multiRest"])) {
            staff.rests.push(child);
        } else if (hasClass(child, ["chord", "beam", "tuplet"])) {
            const notes = notesIn(child);
            const all = stretch !== null && notes.length > 0 && notes.every((note) => stretch.hides(note.id));
            readLayer(child, staff, stretch, keepStems || (child.classList.contains("beam") && !all));
            markGroup(child, all, stretch?.rhythm === true, keepStems);
        } else {
            readLayer(child, staff, stretch, keepStems);
        }
    }
}

function notesIn(element: EngravedElement): EngravedElement[] {
    return childrenOf(element).flatMap((child) => (child.classList.contains("note") ? [child] : notesIn(child)));
}

/**
 * A chord's, a beam's or a tuplet's own parts, hidden when every note in it is: a chord's stem, dots and articulation, a
 * beam's bars, a tuplet's number and bracket; with the rhythm all but the articulation stay.
 */
function markGroup(group: EngravedElement, all: boolean, rhythm: boolean, keepStems: boolean): void {
    for (const part of childrenOf(group)) {
        if (part.classList.contains("artic")) {
            hide(part, all);
        } else if (hasClass(part, RHYTHM_PARTS)) {
            hide(part, rhythmPartHides(part, all, rhythm, keepStems));
        } else if (part.tagName.toLowerCase() === "polygon" || hasClass(part, ["tupletNum", "tupletBracket"])) {
            hide(part, all && !rhythm);
        }
    }
}

/** A note's parts hidden or shown, and its head where it is drawn. */
function readNote(note: EngravedElement, stretch: ClosedStretch | null, keepStems: boolean): Head {
    const hidden = stretch?.hides(note.id) === true;
    let at: Point = { x: Number.NaN, y: Number.NaN };
    for (const part of childrenOf(note)) {
        if (part.classList.contains("notehead")) {
            at = pointsOf(part)[0] ?? at;
        }
        if (hasClass(part, ["notehead", "accid", "artic"])) {
            hide(part, hidden);
        } else if (hasClass(part, RHYTHM_PARTS)) {
            hide(part, rhythmPartHides(part, hidden, stretch?.rhythm === true, keepStems));
        }
    }
    return { ...at, hidden, within: stretch?.within(note.id) === true };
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

/** A bar's rests, ledger lines and the marks after its staves, and its label. */
function markBar(bar: Bar, stretch: ClosedStretch | null, counts: readonly StaffCount[]): void {
    const open = counts.reduce((sum, count) => sum + count.open, 0);
    bar.staves.forEach((staff, index) => {
        const count = counts[index] ?? { closed: 0, open: 0 };
        // A rest in the stretch hides on a staff whose notes there are all closed; with every note closed, on any staff.
        const restsClosed = stretch !== null && !stretch.rhythm && count.open === 0 && (count.closed > 0 || open === 0);
        for (const rest of staff.rests) {
            hide(rest, restsClosed && stretch.within(rest.id));
        }
        for (const dash of staff.ledgers) {
            hide(dash, stretch !== null && ledgerClosed(dash, staff.heads));
        }
    });
    for (const mark of bar.marks) {
        hide(mark, stretch !== null && markClosed(mark, bar, stretch));
    }
    const closed = bar.staves.some((staff) => staff.heads.some((head) => head.hidden));
    bar.element.classList.toggle(CLOSED_BAR, closed);
    if (closed && stretch !== null) {
        bar.element.setAttribute("role", "img");
        bar.element.setAttribute("aria-label", stretch.label);
    } else {
        bar.element.removeAttribute("role");
        bar.element.removeAttribute("aria-label");
    }
}

/** A ledger line's dash hides under a closed head and over no open one (the dashes are the staff's, not the note's). */
function ledgerClosed(dash: EngravedElement, heads: readonly Head[]): boolean {
    const xs = pointsOf(dash).map((point) => point.x);
    const under = heads.filter((head) => head.x >= Math.min(...xs) && head.x <= Math.max(...xs));
    return under.length > 0 && under.every((head) => head.hidden);
}

/** Whether a mark after the staves hides: a fingering digit with its note, a slur or tie with the note nearest its start, the rest by their staff. */
function markClosed(mark: EngravedElement, bar: Bar, stretch: ClosedStretch): boolean {
    if (mark.classList.contains("fing")) {
        return stretch.hides(mark.id.replace(/^fing-/, ""));
    }
    const start = leftmost(pointsOf(mark));
    if (start === null) {
        return false;
    }
    if (hasClass(mark, ON_NOTES)) {
        // A tie is the rhythm's, a slur is not (E-closed-5).
        return !(stretch.rhythm && mark.classList.contains("tie")) && nearest(bar.staves.flatMap((staff) => staff.heads), start, true)?.hidden === true;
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

/** Every point an element and its descendants are drawn at, in the page's units: glyphs, paths, lines, texts. */
export function pointsOf(element: EngravedElement): Point[] {
    const own = ownNumbers(element);
    const points: Point[] = [];
    for (let i = 0; i + 1 < own.length; i += 2) {
        points.push({ x: own[i], y: own[i + 1] });
    }
    return [...points, ...childrenOf(element).flatMap(pointsOf)];
}

/** The coordinates an element itself is drawn at, x then y: Verovio's glyphs by their `translate`, paths, lines and texts. */
function ownNumbers(element: EngravedElement): number[] {
    const numbers = (text: string | null): number[] => (text?.match(/-?\d+(?:\.\d+)?/g) ?? []).map(Number);
    switch (element.tagName.toLowerCase()) {
        case "use":
            return numbers(/translate\(([^)]*)\)/.exec(element.getAttribute("transform") ?? "")?.[1] ?? null).slice(0, 2);
        case "path":
            return numbers(element.getAttribute("d"));
        case "polygon":
        case "polyline":
            return numbers(element.getAttribute("points"));
        case "ellipse":
        case "circle":
            return [...numbers(element.getAttribute("cx")), ...numbers(element.getAttribute("cy"))];
        case "text":
        case "rect":
            return [...numbers(element.getAttribute("x")).slice(0, 1), ...numbers(element.getAttribute("y")).slice(0, 1)];
        default:
            return [];
    }
}
