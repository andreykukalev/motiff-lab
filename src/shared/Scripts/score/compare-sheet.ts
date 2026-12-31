// Two places of a piece one under the other, beat under beat (kit «Полка», «Сравнение»; canvas F-07, F-19…F-24, BP-07): what is
// common grey, what differs in ink and in one frame round both rows, with what became what in words between them. music-core compares
// them and writes both rows as one document, Verovio engraves it, Swift gives the words; this lays them out (compare-layout.ts).
import { type Column, type FoldRun, type Layout, layOut, stacked } from "./compare-layout.js";
import { drawOpening, type Opening, openingOf } from "./compare-opening.js";
import { element } from "./draft-elements.js";
import { type Strip, strips } from "./draft-strip.js";

/** One of the two places. */
export interface ComparedRow {
    /** Its number and its name by hand, empty without one, and its address. */
    number: string;
    name: string;
    address: string;
    /** What VoiceOver says of the row, and of its button while it is still and while it sounds. */
    spoken: string;
    play: string;
    pause: string;
}

/** What one frame is round: the pairs of bars from 0, the words between the rows, what VoiceOver says and the elements that differ. */
export interface Difference {
    from: number;
    to: number;
    lines: string[];
    spoken: string;
    notes: string[];
}

/** Same bars that may be folded: the pairs from 0, their address in each row, what both are and what VoiceOver says of it. */
export interface Fold {
    from: number;
    to: number;
    first: string;
    second: string;
    word: string;
    spoken: string;
}

export interface Compared {
    /** Both rows engraved as one line. */
    notes: string;
    /** What is common and what differs is marked: not where little is common or the meters differ. */
    compared: boolean;
    rows: ComparedRow[];
    /** The bars' numbers over each row, a pair each; empty for a row that has no bar there. */
    bars: { first: string; second: string }[];
    differences: Difference[];
    folds: Fold[];
    /** How much larger than usual the musician reads the words. */
    text: number;
}

/** What sounds: a row by its index, or a difference by its; null: not that. */
export interface Sounding {
    row: number | null;
    difference: number | null;
}

/** What the musician does: plays a row or a difference, stops what sounds, touches the paper. */
export type ComparePress = { play: number } | { difference: number } | { pause: true } | { paper: true };

/** The kit's measures the places are laid out by, in pixels. */
export interface CompareKit {
    /** The room beside the notes, by the window's width. */
    side: () => number;
    tile: number;
    tileHeight: number;
    gap: number;
    head: number;
    numbers: number;
}

interface Row {
    strip: Strip;
    head: HTMLElement;
    play: HTMLButtonElement;
    numbers: HTMLElement[];
    tiles: HTMLElement[];
}

/** The engraving measured before it is cut: everything in its own pixels. */
interface Measured {
    columns: Column[];
    folds: FoldRun[];
    /** Where what differs begins and ends, from the left of the engraving. */
    marks: Column[];
}

export class CompareSheet {
    private sheet: Compared | null = null;
    private rows: Row[] = [];
    private measured: Measured = { columns: [], folds: [], marks: [] };
    private frames: HTMLButtonElement[] = [];
    private words: HTMLElement[] = [];
    /** The runs the musician unfolded, by index. */
    private readonly opened = new Set<number>();
    private sounding: Sounding = { row: null, difference: null };

    constructor(private readonly root: HTMLElement, private readonly kit: CompareKit, private readonly pressed: (press: ComparePress) => void) {
        // The paper is all round the rows.
        root.parentElement!.addEventListener("click", (event) => this.click(event));
        addEventListener("resize", () => this.arrange(false));
    }

    /** Draws the places anew; what was unfolded stays while they are the same. */
    show(sheet: Compared): void {
        const addresses = (of: Compared | null): string => JSON.stringify(of?.folds.map((fold) => [fold.first, fold.second]));
        if (addresses(sheet) !== addresses(this.sheet)) this.opened.clear();
        this.sheet = sheet;
        this.root.style.setProperty("--text", String(sheet.text));
        this.root.classList.toggle("plain", !sheet.compared);
        this.root.replaceChildren();
        const found = this.engraved(sheet);
        this.rows = found.map((strip, index) => this.row(strip, index));
        this.frames = sheet.differences.map((difference) => {
            const frame = element("button", "differs");
            frame.setAttribute("aria-label", difference.spoken);
            return frame;
        });
        this.words = sheet.differences.map((difference) => {
            const words = element("div", "words");
            words.setAttribute("aria-hidden", "true");
            words.append(...difference.lines.map((line) => Object.assign(element("div", ""), { textContent: line })));
            return words;
        });
        this.root.append(...this.rows.map((row, index) => this.group(row, sheet.rows[index]!)), ...this.frames, ...this.words);
        this.arrange(false);
        this.sound(this.sounding);
    }

    /** What sounds now is lit; a difference that sounds comes into view. */
    sound(sounding: Sounding): void {
        const other = sounding.difference !== this.sounding.difference;
        this.sounding = sounding;
        this.rows.forEach(({ play }, index) => {
            const sounds = sounding.row === index;
            const row = this.sheet!.rows[index]!;
            play.classList.toggle("sounds", sounds);
            play.setAttribute("aria-label", sounds ? row.pause : row.play);
        });
        this.frames.forEach((frame, index) => frame.classList.toggle("sounds", sounding.difference === index));
        const lit = sounding.difference === null ? undefined : this.frames[sounding.difference];
        if (other) lit?.scrollIntoView({ block: "nearest", inline: "nearest", behavior: still() ? "auto" : "smooth" });
    }

    /** The panels round the places are away: nothing is pressed but the paper. */
    bare(away: boolean): void {
        this.root.classList.toggle("bare", away);
        for (const button of this.root.querySelectorAll("button")) button.disabled = away;
    }

    // MARK: The engraving

    /** The engraving measured, what differs marked in it, and cut into its two rows. */
    private engraved(sheet: Compared): Strip[] {
        const stand = element("div", "engraving");
        stand.innerHTML = sheet.notes;
        this.root.append(stand);
        const engraving = stand.querySelector("svg")!;
        const { width, height } = engraving.viewBox.baseVal;
        engraving.setAttribute("width", String(width));
        engraving.setAttribute("height", String(height));
        const measures = [...engraving.querySelectorAll<SVGGraphicsElement>("g.measure")];
        measures.forEach((measure, bar) => (measure.dataset.bar = String(bar)));
        const origin = engraving.getBoundingClientRect().left;
        const columns = columnsOf(measures, origin);
        const marks = sheet.differences.map((difference) => marked(engraving, measures, difference, columns, origin));
        const openings = sheet.folds.map((fold) => fold.to + 1 < measures.length ? sheet.rows.map((_, row) => openingOf(measures, row, fold.to + 1, columns[fold.to + 1]!.left)) : []);
        for (const [first, second] of openings) {
            if (first && second) alike(first, second);
        }
        const found = strips(engraving, sheet.rows.map(() => ({ lines: [], onsets: [], bars: [], edited: [] })), this.kit.gap);
        stand.remove();
        found.forEach((strip, row) => {
            const units = unitsOf(strip);
            sheet.folds.forEach((fold, index) => {
                const opening = openings[index]![row];
                if (opening !== undefined) drawOpening(strip, fold.to + 1, columns[fold.to + 1]!.left, opening, units);
            });
        });
        this.measured = { columns, marks, folds: sheet.folds.map(({ from, to }, index) => ({ from, to, opening: Math.max(0, ...openings[index]!.map((opening) => opening.width)) })) };
        return found;
    }

    // MARK: The parts

    private row(strip: Strip, index: number): Row {
        const sheet = this.sheet!;
        const row = sheet.rows[index]!;
        const head = element("div", "head");
        const play = element("button", "play");
        const said = [["number", row.number], ["name", row.name], ["address", row.address]].filter(([, text]) => text !== "").map(([name, text]) => Object.assign(element("span", name!), { textContent: text }));
        head.append(play, ...said);
        const side = index === 0 ? "first" : "second";
        const numbers = sheet.bars.map((bar) => Object.assign(element("div", "bar"), { textContent: bar[side] }));
        const tiles = sheet.folds.map((fold, at) => {
            const tile = element("button", "tile");
            tile.dataset.fold = String(at);
            tile.setAttribute("aria-label", fold.spoken);
            tile.append(Object.assign(element("span", "where"), { textContent: fold[side] }), Object.assign(element("span", "same"), { textContent: fold.word }), element("span", "unfold"));
            return tile;
        });
        return { strip, head, play, numbers, tiles };
    }

    private group({ strip, head, numbers, tiles }: Row, row: ComparedRow): HTMLElement {
        const group = element("section", "row");
        group.setAttribute("role", "group");
        group.setAttribute("aria-label", row.spoken);
        const line = element("div", "line");
        line.append(head);
        const notes = element("div", "notes");
        notes.setAttribute("aria-hidden", "true");
        notes.append(strip.picture, ...numbers);
        group.append(line, notes, ...tiles);
        return group;
    }

    // MARK: Where all stands

    /** Puts every part where it belongs; with `moves` the bars go there before the eyes. */
    private arrange(moves: boolean): void {
        if (this.sheet === null) return;
        const { kit, measured, rows, sheet } = this;
        this.root.classList.toggle("moves", moves);
        const { text } = sheet;
        const room = document.documentElement.clientWidth - 2 * kit.side();
        const layout = layOut(measured.columns, measured.folds, this.opened, { room, tile: kit.tile * text, gap: kit.gap, least: LEAST, most: MOST });
        const width = Math.max(layout.width, room);
        this.root.style.width = `${width}px`;
        const words = this.words.map((each, index) => ({ middle: middle(this.span(index, layout)), width: each.offsetWidth }));
        const stands = stacked(words, rows[1]!.head.offsetWidth, width, kit.gap);
        const step = Math.max(0, ...this.words.map((each) => each.offsetHeight)) + kit.gap;
        const head = kit.head * text, numbers = kit.numbers * text;
        const over = Math.max(0, ...stands.map(({ level }) => level)) * step;
        const secondHead = head + numbers + rows[0]!.strip.height * layout.scale + over + (stands.length > 0 ? kit.gap : 0);
        const tops = [0, secondHead];
        rows.forEach((row, index) => {
            row.head.parentElement!.style.top = `${tops[index]}px`;
            this.put(row, tops[index]! + head, layout, numbers);
        });
        const bottom = secondHead + head + numbers + rows[1]!.strip.height * layout.scale;
        this.root.style.height = `${bottom + kit.gap}px`;
        this.frames.forEach((frame, index) => {
            const { left, right } = this.span(index, layout);
            Object.assign(frame.style, { left: `${left - kit.gap}px`, top: `${head}px`, width: `${right - left + 2 * kit.gap}px`, height: `${bottom - head}px` });
        });
        this.words.forEach((each, index) => {
            const { left, level } = stands[index]!;
            Object.assign(each.style, { left: `${left}px`, top: `${secondHead + (level === 0 ? (head - each.offsetHeight) / 2 : -level * step)}px` });
        });
    }

    /** The notes of a row, `top` from the top, its bars where the layout has them, their numbers over them and its tiles between. */
    private put({ strip, numbers, tiles }: Row, top: number, layout: Layout, over: number): void {
        const { kit, measured, sheet } = this;
        const { scale } = layout;
        const { picture } = strip;
        Object.assign(picture.style, { left: "0", top: `${top + over}px`, width: `${strip.width * scale}px`, height: `${strip.height * scale}px` });
        const units = unitsOf(strip);
        const folded = (bar: number): boolean => layout.bars[bar] === null;
        for (const measure of picture.querySelectorAll<SVGGElement>("g.measure")) {
            const bar = Number(measure.dataset.bar);
            const fold = measured.folds.findIndex((each) => each.to + 1 === bar);
            measure.classList.toggle("folded", folded(bar));
            measure.classList.toggle("opens", fold >= 0 && layout.tiles[fold] !== null);
            const at = layout.bars[bar] ?? layout.tiles[measured.folds.findIndex((each) => bar >= each.from && bar <= each.to)]!;
            measure.style.transform = `translate(${(at / scale - measured.columns[bar]!.left) * units}px, 0px)`;
        }
        picture.classList.toggle("cut", folded(0));
        numbers.forEach((number, bar) => {
            number.hidden = folded(bar) || number.textContent === "";
            Object.assign(number.style, { left: `${layout.bars[bar] ?? 0}px`, top: `${top}px` });
        });
        const lines = strip.lines[0]!;
        const middleOfNotes = top + over + (lines.y + lines.height / 2) * scale;
        tiles.forEach((tile, at) => {
            const left = layout.tiles[at] ?? null;
            tile.hidden = left === null;
            if (left !== null) Object.assign(tile.style, { left: `${left}px`, top: `${middleOfNotes - kit.tileHeight * sheet!.text / 2}px` });
        });
    }

    /** Where what differs stands on the screen. A difference is never in a folded bar. */
    private span(index: number, layout: Layout): Column {
        const { from, to } = this.sheet!.differences[index]!;
        const mark = this.measured.marks[index]!;
        const at = (x: number, bar: number): number => layout.bars[bar]! + (x - this.measured.columns[bar]!.left) * layout.scale;
        return { left: at(mark.left, from), right: at(mark.right, to) };
    }

    // MARK: Touches

    /** Whether a touch is on a row's notes, between their lines and signs too. */
    private onNotes({ clientX, clientY }: MouseEvent): boolean {
        return this.rows.some(({ strip }) => {
            const { left, right, top, bottom } = strip.picture.getBoundingClientRect();
            return clientX >= left && clientX <= right && clientY >= top && clientY <= bottom;
        });
    }

    private click(event: MouseEvent): void {
        const button = (event.target as Element).closest("button");
        if (button === null) return this.onNotes(event) ? undefined : this.pressed({ paper: true });
        const row = this.rows.findIndex(({ play }) => play === button);
        if (row >= 0) return this.pressed(this.sounding.row === row ? { pause: true } : { play: row });
        const difference = this.frames.indexOf(button);
        if (difference >= 0) return this.pressed(this.sounding.difference === difference ? { pause: true } : { difference });
        this.opened.add(Number(button.dataset.fold));
        this.arrange(true);
    }
}

/** Each pair of bars from the right line of the one before to its own, whichever row draws it; the first begins after its clef, key and metre. */
function columnsOf(measures: SVGGraphicsElement[], origin: number): Column[] {
    const columns: Column[] = [];
    for (const measure of measures) {
        const rights = [...measure.querySelectorAll(":scope > g.staff > path")].map((line) => line.getBoundingClientRect().right - origin);
        const heads = [...measure.querySelectorAll(":scope > g.staff > g.layer > *")].map((part) => part.getBoundingClientRect()).filter((box) => box.width > 0).map((box) => box.left - origin);
        const right = Math.max(...rights);
        columns.push({ left: columns.at(-1)?.right ?? Math.min(right, ...heads.map((left) => left - BEFORE_FIRST)), right });
    }
    return columns;
}

/** How small and how large the notes may be beside how they are engraved: smaller they are hard to read, and the rest folds. */
const LEAST = 0.8;
const MOST = 1.25;

/** The room before the first note in which the first bar begins, in the engraving's pixels. */
const BEFORE_FIRST = 6;

/** Marks what differs in the engraving and answers how wide it is: its notes, or all of a bar only one place has. */
function marked(engraving: SVGSVGElement, measures: SVGGraphicsElement[], difference: Difference, columns: Column[], origin: number): Column {
    const inked = new Set(difference.notes.flatMap((id) => [...engraving.querySelectorAll<SVGGraphicsElement>(`#${CSS.escape(id)}, [id^="${CSS.escape(id)}-"]`)]));
    for (const note of inked) note.classList.add("ink");
    // A stem or a beam all of whose notes differ differs with them.
    for (const group of new Set([...inked].flatMap((note) => [note.closest("g.chord"), note.closest("g.beam"), note.closest("g.tuplet")]).filter((each) => each !== null))) {
        if ([...group.querySelectorAll("g.note, g.rest")].every((note) => note.closest(".ink") !== null)) group.classList.add("ink");
    }
    const bars = measures.slice(difference.from, difference.to + 1);
    const staves = Math.max(...measures.map((measure) => measure.querySelectorAll(":scope > g.staff").length));
    const lone = bars.some((measure) => measure.querySelectorAll(":scope > g.staff").length < staves);
    if (lone) for (const layer of bars.flatMap((measure) => [...measure.querySelectorAll(":scope > g.staff > g.layer")])) layer.classList.add("ink");
    // A note held on differs in the bars after it too; the frame is round the bar it begins in.
    const boxes = lone ? [] : [...inked].filter((note) => bars.some((measure) => measure.contains(note))).map((note) => note.getBoundingClientRect());
    return boxes.length === 0
        ? { left: columns[difference.from]!.left, right: columns[difference.to]!.right }
        : { left: Math.min(...boxes.map((box) => box.left)) - origin, right: Math.max(...boxes.map((box) => box.right)) - origin };
}

/** Both rows go on after a tile at the same place: the narrower opening is moved to begin where the other does. */
function alike(first: Opening, second: Opening): void {
    const width = Math.max(first.width, second.width);
    for (const opening of [first, second]) {
        for (const sign of opening.signs) sign.by -= width - opening.width;
        opening.width = width;
    }
}

/** The units of the notes in a pixel of the engraving. */
function unitsOf({ picture, width }: Strip): number {
    return picture.querySelector<SVGSVGElement>("svg.definition-scale")!.viewBox.baseVal.width / width;
}

const middle = ({ left, right }: Column): number => (left + right) / 2;

const still = (): boolean => matchMedia("(prefers-reduced-motion: reduce)").matches;
