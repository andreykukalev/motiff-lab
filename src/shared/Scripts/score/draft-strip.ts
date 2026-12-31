// The rows of the draft's sheet cut out of one engraving (kit «Полка», «Дорожки»): music-core writes the rows as groups of
// staves in the same measures (`drafts.notation`), Verovio sets bar under bar, and here each row gets a picture of its own,
// so a name stands between them and «Написано» stays while the tries go under it. The places it answers are in the pixels
// of the picture, measured once, before the cut.
import type { Anchor } from "./draft-rows.js";
import type { Box } from "./draft-elements.js";

/** What a row is found by in the engraving (music-core's `drafts.notation` and `drafts.lanes`). */
export interface RowNotes {
    /** The id of what draws each bar's right line; empty where nobody asks where the bars or the notes are. */
    lines: string[];
    /** Where notes begin and a note there. */
    onsets: [number, string][];
    /** Where each bar begins and ends, in ticks. */
    bars: { number: number; onset: number; end: number }[];
    /** The notes changed by hand, whose heads are marked; a tied one's every part. */
    edited: string[];
}

/** A bar's place in a row: its edges, the line of notes it is on. */
export interface BarPlace {
    left: number;
    right: number;
    line: number;
}

/** A clef: its edges, and the sign that draws it. */
export interface Clef {
    x: number;
    right: number;
    sign: SVGUseElement;
}

export interface Strip {
    picture: SVGSVGElement;
    width: number;
    height: number;
    anchors: Anchor[];
    bars: BarPlace[];
    /** Each line of notes: its room, over all its staves. */
    lines: Box[];
    /** The room of each staff with all its notes, from top to bottom. */
    staves: Box[];
    clefs: Clef[][];
    /** The heads of the notes changed by hand. */
    edited: Box[];
}

/** The rows `rows` of an engraving that stands in the page, each with its own picture; `pad` is left over and under the notes, and the signs' shapes go
 *  with the row `shapes`, for the others to use while it stands. */
export function strips(engraving: SVGSVGElement, rows: RowNotes[], pad: number, shapes = 0): Strip[] {
    const measure = new Measure(engraving);
    const measures = [...engraving.querySelectorAll<SVGGraphicsElement>("g.measure")];
    const cuts = rows.map((row, index) => {
        // A row has no staves in a measure where it has no bar; music-core names each by its row, one below another (RowsNotation).
        const own = measures.map((bar) => [...bar.querySelectorAll<SVGGraphicsElement>(`:scope > g.staff[id^="r${index}_"]`)]);
        return { row, own, places: placesOf(engraving, row, own, measure) };
    });
    // Between the staves of a row and the next one's lies the edge that what belongs to no staff (a tie, a line) is told by.
    const drawn = cuts.map(({ own }) => own.find((bar) => bar.length > 0)!);
    const edges = drawn.slice(1).map((staves, index) => (measure.staffLines(drawn[index]!.at(-1)!).bottom + measure.staffLines(staves[0]!).top) / 2);
    const rowAt = (y: number): number => edges.filter((edge) => edge < y).length;
    // What is not drawn (a bar's number of Verovio's own) has no place.
    const loose = looseParts(engraving, rows.length > 1).filter((part) => measure.box(part).height > 0).map((part) => ({ part, row: rowAt(measure.box(part).y + measure.box(part).height / 2) }));
    return cuts.map(({ own, places }, index) => {
        const mine = loose.filter((each) => each.row === index).map((each) => each.part);
        const boxes = [...own.flat(), ...mine].map((part) => measure.box(part));
        const top = Math.min(...boxes.map((box) => box.y)) - pad;
        const height = Math.max(...boxes.map((box) => box.y + box.height)) + pad - top;
        const lower = <T extends Box>(box: T): T => ({ ...box, y: box.y - top });
        const picture = rows.length > 1 ? cut(engraving, index === shapes, new Set([...own.flat(), ...mine])) : engraving;
        // The notes' own units keep their size in the shorter picture.
        const within = picture.querySelector("svg.definition-scale")!;
        within.setAttribute("width", String(measure.width));
        within.setAttribute("height", String(measure.height));
        picture.setAttribute("viewBox", `0 ${top} ${measure.width} ${height}`);
        picture.setAttribute("width", String(measure.width));
        picture.setAttribute("height", String(height));
        return { picture, width: measure.width, height, ...places, lines: places.lines.map(lower), staves: places.staves.map(lower), edited: places.edited.map(lower) };
    });
}

type Places = Pick<Strip, "anchors" | "bars" | "lines" | "staves" | "clefs" | "edited">;

/** Where a row's notes, bars, lines of notes, staves and clefs stand in the engraving. */
function placesOf(engraving: SVGSVGElement, row: RowNotes, own: SVGGraphicsElement[][], measure: Measure): Places {
    const systems = [...engraving.querySelectorAll("g.system")];
    const lineOf = (part: Element): number => systems.indexOf(part.closest("g.system")!);
    const find = (id: string): SVGGraphicsElement | null => engraving.querySelector<SVGGraphicsElement>(`#${CSS.escape(id)}`);
    const anchors = row.onsets.flatMap(([tick, id]) => {
        const note = find(id);
        if (note === null) return [];
        const head = measure.box(note.querySelector<SVGGraphicsElement>(".notehead") ?? note);
        return [{ tick, x: head.x + head.width / 2, line: lineOf(note) }];
    });
    const lines = systems.map((_, line) => union(own.flat().filter((staff) => lineOf(staff) === line).map((staff) => measure.box(staff))));
    const bars: BarPlace[] = [];
    row.lines.forEach((id, index) => {
        const at = find(id);
        if (at === null) return;
        const line = lineOf(at);
        const ends = at.matches(".barLine") ? at : at.querySelector<SVGGraphicsElement>(":scope > g.barLine");
        const box = measure.box(ends ?? at);
        const before = bars.at(-1);
        const onset = row.bars[index]?.onset ?? 0;
        // The first bar of a line begins after its clef, key and metre: just before its first note.
        const begins = anchors.find((anchor) => anchor.tick >= onset && anchor.line === line)?.x ?? lines[line]!.x;
        bars.push({ left: before?.line === line ? before.right : begins - measure.noteRoom, right: box.x + box.width, line });
    });
    const drawn = own.filter((bar) => bar.length > 0);
    const staves = drawn[0]!.map((_, index) => union(drawn.map((bar) => measure.box(bar[index]!))));
    const clefs = drawn[0]!.map((_, index) => drawn.flatMap((bar) => [...bar[index]!.querySelectorAll<SVGUseElement>("g.clef > use")])
        .map((sign) => {
            const { x, width } = measure.box(sign);
            return { x, right: x + width, sign };
        }));
    const parts = (id: string): NodeListOf<Element> => engraving.querySelectorAll(`#${CSS.escape(id)}, [id^="${CSS.escape(id)}-"]`);
    const edited = row.edited.flatMap((id) => [...parts(id)]).flatMap((note) => [...note.querySelectorAll<SVGGraphicsElement>(".notehead")]).map((head) => measure.box(head));
    return { anchors, bars, lines, staves, clefs, edited };
}

/** What stands beside the staves in the measures and lines of notes: braces, bar lines, each stroke of theirs alone, ties. */
function looseParts(engraving: SVGSVGElement, several: boolean): SVGGraphicsElement[] {
    const strokes = [...engraving.querySelectorAll<SVGGraphicsElement>("g.measure > g.barLine > *, g.system > g.grpSym")];
    const beside = [...engraving.querySelectorAll<SVGGraphicsElement>("g.measure > g:not(.staff, .barLine)")];
    // One line joins all the staves at the left: it is drawn again for each row (`cut`).
    const joined = several ? [] : [...engraving.querySelectorAll<SVGGraphicsElement>("g.system > path")];
    return [...strokes, ...beside, ...joined];
}

/** The row's own parts moved into a picture like the engraving's, `shaped` with the signs' shapes. */
function cut(engraving: SVGSVGElement, shaped: boolean, parts: Set<Element>): SVGSVGElement {
    const copy = (from: Element): Element | null => {
        if (parts.has(from)) return from;
        if (from.matches("defs, style")) return shaped ? from : null;
        const held = [...from.children].map(copy).filter((child) => child !== null);
        if (held.length === 0) return null;
        const shell = from.cloneNode(false) as Element;
        if (shell.id !== "" && shell.id !== engraving.id) shell.removeAttribute("id");
        shell.append(...held);
        return shell;
    };
    const joined = engraving.querySelector<SVGPathElement>("g.system > path");
    const picture = copy(engraving) as SVGSVGElement;
    const line = joined?.cloneNode() as SVGPathElement | undefined;
    const strokes = [...picture.querySelectorAll<SVGPathElement>("g.measure")].at(0)?.querySelectorAll<SVGPathElement>(":scope > g.staff > path");
    if (line !== undefined && strokes !== undefined && strokes.length > 0) {
        const height = (path: SVGPathElement): string => path.getAttribute("d")!.split(" ")[1]!;
        const x = line.getAttribute("d")!.split(" ")[0];
        line.setAttribute("d", `${x} ${height(strokes[0]!)} L${x!.slice(1)} ${height(strokes[strokes.length - 1]!)}`);
        picture.querySelector("g.system")?.prepend(line);
    }
    return picture;
}

function union(boxes: Box[]): Box {
    const x = Math.min(...boxes.map((box) => box.x));
    const y = Math.min(...boxes.map((box) => box.y));
    return { x, y, width: Math.max(...boxes.map((box) => box.x + box.width)) - x, height: Math.max(...boxes.map((box) => box.y + box.height)) - y };
}

/** The engraving's own pixels, whatever the page is scrolled to. */
class Measure {
    readonly width: number;
    readonly height: number;
    /** The room before a note in which its bar begins, after a clef: a staff space. */
    readonly noteRoom: number;
    private readonly origin: DOMRect;

    constructor(engraving: SVGSVGElement) {
        this.origin = engraving.getBoundingClientRect();
        this.width = this.origin.width;
        this.height = this.origin.height;
        const staff = engraving.querySelector("g.staff");
        const { top, bottom } = staff === null ? { top: 0, bottom: 0 } : this.staffLines(staff);
        this.noteRoom = (bottom - top) / 4 * NOTE_ROOM_SPACES;
    }

    box(part: Element): Box {
        const box = part.getBoundingClientRect();
        return { x: box.left - this.origin.left, y: box.top - this.origin.top, width: box.width, height: box.height };
    }

    /** A staff's own lines, without its notes. */
    staffLines(staff: Element): { top: number; bottom: number } {
        const lines = union([...staff.querySelectorAll(":scope > path")].map((line) => this.box(line)));
        return { top: lines.y, bottom: lines.y + lines.height };
    }
}

/** How far before its first note a line's first bar begins, in staff spaces, half its head included. */
const NOTE_ROOM_SPACES = 1.5;
