// The draft's sheet (kit «Полка», «Дорожки»; canvas B-11, B-29, DR-21…DR-23): «Написано» and the tries one under another,
// bar under bar, on one sheet that a finger moves sideways under names and clefs that stand. The page itself scrolls, so
// iPadOS draws its bar and its flick. music-core gives the rows and their notes, Verovio their picture, Swift the words;
// this lays them out, draws the frames round what differs and the line of the sound, and goes after it (draft-rows.ts).
import { type BarPlace, type Clef, type RowNotes, type Strip, strips } from "./draft-strip.js";
import { clefInForce, Following, roomAt, scrollFor, soundAt } from "./draft-rows.js";
import type { Box } from "./excerpt.js";

export interface SheetRow extends RowNotes {
    variant: string;
    /** Which engraving it is in; rows of the first stand under one another in time, any other goes at its own pace. */
    document: number;
    differences: { hand: string; onset: number; end: number }[];
    title: string;
    /** The title is the musician's own name for the try. */
    own: boolean;
    detail: string;
    written: boolean;
    /** What VoiceOver says of its «•••»; empty for what is written, which has none. */
    more: string;
    size: string;
    /** It cannot stand in the piece. */
    apart: boolean;
    /** What VoiceOver says of the row, and of its button while it is still and while it sounds. */
    spoken: string;
    play: string;
    pause: string;
}

export interface Sheet {
    notes: string[];
    rows: SheetRow[];
    /** «Открыть в нотах»; empty where the piece's notes no longer hold the place. */
    open: string;
    /** The row whose notes are changed by hand on the lanes under the sheet: it stands alone, in one line, without its name; empty when none is. */
    editing: string;
    /** How much larger than usual the musician reads the words. */
    text: number;
}

/** A row's «•••» and where it is in the window, in pixels: the app's menu stands at it. */
export interface More {
    variant: string;
    left: number;
    top: number;
    width: number;
    height: number;
}

/** What the musician does on the sheet: plays or stops a row, chooses one, opens the place in the notes, touches the paper, asks what a try can do. */
export type SheetPress = { play: string } | { choose: string } | { open: true } | { paper: true } | { more: More };

/** The kit's measures the sheet is laid out by, in pixels. */
export interface Kit {
    notes: number;
    framePad: number;
}

/** What tells where the sound is at a moment: the page's clock over the player's words. */
export interface Clock {
    readonly playing: boolean;
    at(now: number): number;
}

interface Row {
    row: SheetRow;
    strip: Strip;
    section: HTMLElement;
    play: HTMLButtonElement;
    line: HTMLElement;
    /** The clefs that stand at the left while the notes go under them. */
    stand: { room: HTMLElement; signs: SVGUseElement[]; width: number };
}

export class DraftSheet {
    private rows: Row[] = [];
    /** One row in several lines, not one line for each. */
    private plain = false;
    private chosen = "";
    private readonly following = new Following();
    private frame = 0;
    private wasPlaying = false;
    /** A finger is on the sheet. */
    private touched = false;
    /** Where the sheet is on its way to after the sound. */
    private goingTo: number | null = null;

    constructor(private readonly root: HTMLElement, private readonly clock: Clock, private readonly kit: Kit, private readonly pressed: (press: SheetPress) => void) {
        const now = (): number => performance.now();
        addEventListener("touchmove", () => this.byHand(), { passive: true });
        addEventListener("wheel", () => this.byHand(), { passive: true });
        addEventListener("touchstart", () => {
            this.touched = true;
            this.goingTo = null;
        }, { passive: true });
        for (const end of ["touchend", "touchcancel"]) addEventListener(end, () => (this.touched = false), { passive: true });
        addEventListener("scroll", () => {
            this.following.scrolled(now());
            this.stand();
        }, { passive: true });
        root.addEventListener("click", (event) => this.click(event.target as Element));
    }

    /** Draws the sheet anew; where it was moved to stays. */
    show(sheet: Sheet): void {
        const at = { left: scrollX, top: scrollY };
        // What a finger was on is gone, and with it the end of its touch.
        this.touched = false;
        this.goingTo = null;
        this.root.style.setProperty("--text", String(sheet.text));
        this.plain = sheet.rows.length === 1 && sheet.editing === "";
        this.root.classList.toggle("plain", this.plain);
        this.root.classList.toggle("editing", sheet.editing !== "");
        this.root.replaceChildren();
        this.rows = sheet.notes.flatMap((notes, document) => this.engraved(notes, sheet.rows.filter((row) => row.document === document), sheet.editing))
            .filter(({ row }) => sheet.editing === "" || row.variant === sheet.editing);
        this.rows.sort((one, other) => sheet.rows.indexOf(one.row) - sheet.rows.indexOf(other.row));
        this.rows.forEach((row, index) => this.lay(row, index === 0, sheet.open));
        this.root.replaceChildren(...this.rows.map((row) => row.section));
        this.choose(this.chosen);
        scrollTo(at);
        this.stand();
        this.draw();
    }

    /** The row chosen, which the sound is of. */
    choose(variant: string): void {
        const moved = variant !== this.chosen;
        this.chosen = variant;
        for (const { row, section } of this.rows) {
            section.classList.toggle("chosen", row.variant === variant && this.rows.length > 1);
            section.querySelector("button.name")?.setAttribute("aria-pressed", String(row.variant === variant));
        }
        if (moved) {
            this.goingTo = null;
            this.intoView();
        }
        this.draw();
    }

    /** The panels round the sheet are away, and with them what is pressed on it. */
    bare(away: boolean): void {
        this.root.classList.toggle("bare", away);
    }

    /** Play was pressed: the sheet goes after the sound at once, wherever it was moved to. */
    followAgain(): void {
        this.following.restart();
        this.goingTo = null;
    }

    /** Draws where the sound is, and goes on doing so while it plays. */
    draw(): void {
        cancelAnimationFrame(this.frame);
        const { playing } = this.clock;
        if (playing !== this.wasPlaying) {
            this.wasPlaying = playing;
            for (const each of this.rows) this.button(each);
        }
        this.sound(performance.now());
        if (playing) this.frame = requestAnimationFrame(() => this.draw());
    }

    // MARK: The rows

    private engraved(notes: string, rows: SheetRow[], alone: string): Row[] {
        const stand = document.createElement("div");
        stand.className = "engraving";
        stand.innerHTML = notes;
        this.root.append(stand);
        const engraving = stand.querySelector("svg")!;
        const { width, height } = engraving.viewBox.baseVal;
        engraving.setAttribute("width", String(width));
        engraving.setAttribute("height", String(height));
        const found = strips(engraving, rows, this.kit.framePad * 2, Math.max(0, rows.findIndex((row) => row.variant === alone)));
        stand.remove();
        return rows.map((row, index) => {
            const [section, play, line] = [element("section", "row"), element("button", "play"), element("div", "sound")];
            return { row, strip: found[index]!, section, play, line, stand: standing(found[index]!) };
        });
    }

    /** The row's name, its notes under it, and what lies over them. */
    private lay(each: Row, first: boolean, open: string): void {
        const { row, strip, section, line, stand } = each;
        section.dataset.variant = row.variant;
        section.setAttribute("role", "group");
        section.setAttribute("aria-label", row.spoken);
        section.classList.toggle("written", first && this.rows.length > 1);
        const notes = element("div", "notes");
        notes.setAttribute("aria-hidden", "true");
        notes.style.width = `${strip.width + 2 * this.kit.notes}px`;
        const laid = element("div", "strip");
        laid.append(strip.picture, ...frames(row, strip, this.kit.framePad).map((box) => placed("differs", box)), ...strip.edited.map((box) => placed("edited", box)), line);
        if (first) notes.append(this.numbers(each));
        notes.append(laid);
        laid.prepend(stand.room);
        section.replaceChildren(element("div", "mark"), this.head(each, open), notes);
    }

    private head(each: Row, open: string): HTMLElement {
        const { row, play } = each;
        const head = element("div", "head");
        const name = element("button", row.own ? "name own" : "name");
        name.textContent = row.title;
        const detail = element("span", row.written || this.rows.length === 1 ? "detail" : "detail changed");
        detail.textContent = row.detail;
        play.addEventListener("click", () => this.pressed({ play: row.variant }));
        this.button(each);
        head.append(play, name, detail, element("span", "between"));
        if (row.written) {
            const button = element("button", "open");
            button.textContent = open;
            button.hidden = open === "";
            button.addEventListener("click", () => this.pressed({ open: true }));
            head.append(button);
        } else {
            const size = element("span", row.apart ? "size apart" : "size");
            size.textContent = row.apart ? `≠ ${row.size}` : row.size;
            head.append(size, this.more(row));
        }
        return head;
    }

    /** A try's «•••». */
    private more(row: SheetRow): HTMLElement {
        const more = element("button", "more");
        more.setAttribute("aria-label", row.more);
        more.addEventListener("click", () => {
            const { left, top, width, height } = more.getBoundingClientRect();
            this.pressed({ more: { variant: row.variant, left, top, width, height } });
        });
        return more;
    }

    /** The row's button: a pause while the row sounds. */
    private button({ row, play }: Row): void {
        const sounds = this.clock.playing && row.variant === this.chosen;
        play.classList.toggle("sounds", sounds);
        play.setAttribute("aria-label", sounds ? row.pause : row.play);
    }

    /** The bars' numbers over their lines of notes. */
    private numbers({ row, strip, stand }: Row): HTMLElement {
        const over = element("div", "numbers");
        const cover = element("div", "cover");
        cover.style.width = `${stand.width}px`;
        over.append(cover);
        strip.bars.forEach((bar, index) => {
            const number = element("span", "number");
            number.textContent = String(row.bars[index]!.number);
            number.style.left = `${this.kit.notes + bar.left}px`;
            number.style.top = `${strip.lines[bar.line]!.y - strip.lines[0]!.y}px`;
            over.append(number);
        });
        return over;
    }

    // MARK: The sound

    private sound(now: number): void {
        const chosen = this.rows.find(({ row }) => row.variant === this.chosen);
        const tick = this.clock.at(now);
        const at = chosen && soundAt(chosen.strip.anchors, chosen.strip.lines.map((line) => line.x + line.width), tick);
        for (const { row, strip, line } of this.rows) {
            const seen = at !== null && at !== undefined && row.document === chosen?.row.document;
            line.hidden = !seen;
            if (!seen) continue;
            const room = strip.lines[at.line] ?? strip.lines[0]!;
            line.style.transform = `translate(${at.x}px, ${room.y}px)`;
            line.style.height = `${room.height}px`;
        }
        if (chosen && at && this.clock.playing) this.follow(chosen, at, tick, now);
    }

    private follow({ row, strip, stand }: Row, at: { x: number; line: number }, tick: number, now: number): void {
        if (this.touched) return;
        if (this.plain) return this.followLine(strip.lines[at.line]!, now);
        const index = row.bars.findIndex((each) => tick < each.end);
        const target = this.following.target(at.x, strip.bars[index]?.left ?? at.x, roomAt(scrollX, innerWidth, this.kit.notes, stand.width), now);
        this.goOnce(target === null ? null : { left: scrollFor(target, index === 0, stand.width) });
    }

    /** In plain notes, which stand in several lines, the line that sounds is brought into view. */
    private followLine(line: Box, now: number): void {
        const notes = this.rows[0]!.strip.picture.getBoundingClientRect().top + scrollY;
        const target = this.following.target(notes + line.y, notes + line.y, { from: scrollY, to: scrollY + innerHeight - line.height }, now);
        this.goOnce(target === null ? null : { top: target - this.kit.notes });
    }

    /** Goes there once, not anew with every frame until it has come; null: it stays, or has come. */
    private goOnce(to: ScrollToOptions | null): void {
        const place = to === null ? null : to.left ?? to.top!;
        if (place !== null && place !== this.goingTo) go(to!);
        this.goingTo = place;
    }

    // MARK: The sheet moved

    private byHand(): void {
        if (this.clock.playing) this.following.byHand(performance.now());
    }

    /** The clefs that stand at the left, those in force there; none before the sheet is moved. */
    private stand(): void {
        const moved = scrollX > 0;
        this.root.classList.toggle("moved", moved);
        if (!moved) return;
        for (const { strip, stand } of this.rows) {
            strip.clefs.forEach((clefs, staff) => show(clefs, clefInForce(clefs.map((clef) => clef.x), scrollX + stand.width), stand.signs[staff]));
        }
    }

    /** The row chosen by the shelf comes into view, between «Написано», which stands, and the sheet's foot. */
    private intoView(): void {
        const row = this.rows.find((each) => each.row.variant === this.chosen);
        if (row === undefined || row.section.classList.contains("written") || this.rows.length === 1) return;
        const { top, bottom } = row.section.getBoundingClientRect();
        const over = this.rows[0]!.section.getBoundingClientRect().height;
        if (bottom > innerHeight) go({ top: scrollY + Math.min(bottom - innerHeight, top - over) });
        else if (top < over) go({ top: scrollY + top - over });
    }

    /** A touch of a row chooses it; of the paper, or of the row chosen, it is the panels'. */
    private click(target: Element): void {
        const variant = target.closest<HTMLElement>("section.row")?.dataset.variant;
        const button = target.closest("button");
        if (button !== null && !button.matches(".name")) return;
        if (variant === undefined || this.root.classList.contains("bare")) this.pressed({ paper: true });
        else if (variant !== this.chosen) this.pressed({ choose: variant });
        // The name of the row chosen says that it is and does nothing.
        else if (button === null) this.pressed({ paper: true });
    }
}

/** The frames round the bars that differ, each as high as its hand's staff with all its notes. */
function frames(row: SheetRow, strip: Strip, pad: number): Box[] {
    return row.differences.flatMap(({ hand, onset, end }) => {
        const bars: BarPlace[] = strip.bars.filter((_, index) => row.bars[index]!.onset >= onset && row.bars[index]!.end <= end);
        const staff = hand === "left" ? strip.staves.at(-1) : strip.staves[0];
        const [first, last] = [bars[0], bars.at(-1)];
        return first && last && staff ? [{ x: first.left, y: staff.y - pad, width: last.right - first.left, height: staff.height + 2 * pad }] : [];
    });
}

/** The brace, the staves' beginning and their clefs, drawn once more to stand while the notes go under them. */
function standing(strip: Strip): Row["stand"] {
    const room = element("div", "stand");
    const signs = strip.clefs.map((clefs) => clefs[0]?.sign.cloneNode() as SVGUseElement);
    const picture = strip.picture.cloneNode(false) as SVGSVGElement;
    const within = strip.picture.querySelector("svg.definition-scale")!.cloneNode(false) as SVGSVGElement;
    const margin = strip.picture.querySelector("g.page-margin")!.cloneNode(false) as SVGGElement;
    const lines = strip.picture.querySelector("g.measure")!.querySelectorAll(":scope > g.staff > path");
    margin.append(...[...strip.picture.querySelectorAll("g.system")].slice(0, 1).flatMap((system) => [...system.querySelectorAll(":scope > path, :scope > g.grpSym")])
        .concat([...lines]).map((part) => part.cloneNode(true)), ...signs.filter(Boolean));
    within.append(margin);
    picture.append(within);
    room.append(picture);
    const width = Math.max(0, ...strip.clefs.map((clefs) => clefs[0]?.right ?? 0)) + CLEF_ROOM;
    Object.assign(room.style, { width: `${width}px`, height: `${strip.height}px`, marginBottom: `${-strip.height}px` });
    return { room, signs, width };
}

/** The room between a clef that stands and its shadow, in pixels. */
const CLEF_ROOM = 6;

/** The clef `index` of a staff in the place of its first one, at that one's size. */
function show(clefs: Clef[], index: number, sign: SVGUseElement | undefined): void {
    const [from, first] = [clefs[index]?.sign, clefs[0]?.sign];
    if (sign === undefined || from === undefined || first === undefined || sign.getAttribute("xlink:href") === from.getAttribute("xlink:href")) return;
    const at = (clef: SVGUseElement): string[] => clef.getAttribute("transform")!.split(/[(,)]/);
    const [, x, , , ...scale] = at(first);
    sign.setAttribute("xlink:href", from.getAttribute("xlink:href")!);
    sign.setAttribute("transform", `translate(${x}, ${at(from)[2]}) scale(${scale.filter(Boolean).join(",")})`);
}

function element<Name extends keyof HTMLElementTagNameMap>(name: Name, className: string): HTMLElementTagNameMap[Name] {
    const made = document.createElement(name);
    made.className = className;
    return made;
}

function placed(className: string, box: Box): HTMLElement {
    const made = element("div", className);
    Object.assign(made.style, { left: `${box.x}px`, top: `${box.y}px`, width: `${box.width}px`, height: `${box.height}px` });
    return made;
}

/** In one movement, at once with «Уменьшение движения». */
function go(to: ScrollToOptions): void {
    scrollTo({ ...to, behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
}
