// The draft's sheet (kit «Полка», «Дорожки»; canvas B-11, B-29, DR-21…DR-23): «Написано» and the tries one under another,
// bar under bar, on one sheet that a finger moves sideways under names and clefs that stand. The page itself scrolls, so
// iPadOS draws its bar and its flick. music-core gives the rows and their notes, Verovio their picture, Swift the words;
// this lays them out, draws the frames round what differs and the line of the sound, and goes after it (draft-rows.ts).
import { type BesideRow, DraftBeside } from "./draft-beside.js";
import { type ChordAt, type ChordSign, chordBand } from "./draft-chords.js";
import type { TryCard } from "./draft-card.js";
import { headOf } from "./draft-head.js";
import { type Box, element, placed } from "./draft-elements.js";
import { clefInForce, Following, roomAt, scrollFor, soundAt, type Turn, turnAt } from "./draft-rows.js";
import { showClef, type Stand, standing } from "./draft-stand.js";
import type { Stretch } from "./draft-stretch.js";
import { type BarPlace, type RowNotes, type Strip, strips } from "./draft-strip.js";

export interface SheetRow extends RowNotes, TryCard {
    variant: string;
    /** Which engraving it is in; rows of the first stand under one another in time, any other goes at its own pace. */
    document: number;
    differences: { hand: string; onset: number; end: number }[];
    title: string;
    /** The title is the musician's own name for the try. */
    own: boolean;
    detail: string;
    written: boolean;
    /** What VoiceOver says of its «•••»; empty for a row that has none: what is written, one not in the draft yet, the recording's. */
    more: string;
    /** What VoiceOver says of the row, and of its button while it is still and while it sounds. */
    spoken: string;
    play: string;
    pause: string;
    /** Shown before it is put into the draft, in a dashed frame. */
    offer: boolean;
    /** The assistant's name where it proposed the row; else empty. */
    asked: string;
    /** The app's guess of what a recording plays. */
    heard: boolean;
    /** Over its bars, one for each: the chords an accompaniment stands on; empty for any other row. */
    chords: ChordSign[];
}

export interface Sheet {
    notes: string[];
    rows: SheetRow[];
    /** The place in the piece's recording, under what is written; null without one. */
    beside: BesideRow | null;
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

/**
 * What the musician does on the sheet: plays a row or stops what sounds, chooses one, opens the place in the notes, touches the paper, asks what a try can
 * do, touches a bar's chord, a button of the recording's row, sets its stretch, puts a try into the piece or takes it out of there.
 */
export type SheetPress = { play: string } | { pause: true } | { choose: string } | { open: true } | { paper: true } | { more: More } | { put: string } | { takeOut: string } | { chord: ChordAt } | { beside: string } | { stretch: Stretch };

/** The row chosen and, while it is compared, the one it takes turns with (`beside`). */
export interface Choice {
    variant: string;
    beside: string | null;
}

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

/** A bar of the first row as it is seen in the window, in pixels: the tick it begins at in the row, its line of notes and its edges. */
export interface BarSeen {
    tick: number;
    line: number;
    left: number;
    top: number;
    right: number;
    bottom: number;
}

interface Row {
    row: SheetRow;
    strip: Strip;
    section: HTMLElement;
    play: HTMLButtonElement;
    line: HTMLElement;
    stand: Stand;
}

export class DraftSheet {
    private rows: Row[] = [];
    /** One row in several lines, not one line for each. */
    private plain = false;
    private choice: Choice = { variant: "", beside: null };
    /** What sounds, one turn after another, and the row whose turn it is; empty before anything is to be heard. */
    private turns: readonly Turn[] = [];
    private sounding = "";
    private readonly following = new Following();
    private frame = 0;
    private wasPlaying = false;
    /** A finger is on the sheet. */
    private touched = false;
    /** Where the sheet is on its way to after the sound. */
    private goingTo: number | null = null;
    private readonly beside: DraftBeside;

    constructor(private readonly root: HTMLElement, private readonly clock: Clock, recording: Clock, private readonly kit: Kit, private readonly pressed: (press: SheetPress) => void) {
        this.beside = new DraftBeside(recording, pressed);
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
        document.querySelector("body > .why")?.remove();
        this.plain = sheet.rows.length === 1 && sheet.editing === "";
        this.root.classList.toggle("plain", this.plain);
        this.root.classList.toggle("editing", sheet.editing !== "");
        this.root.replaceChildren();
        this.rows = sheet.notes.flatMap((notes, document) => this.engraved(notes, sheet.rows.filter((row) => row.document === document), sheet.editing))
            .filter(({ row }) => sheet.editing === "" || row.variant === sheet.editing);
        this.rows.sort((one, other) => sheet.rows.indexOf(one.row) - sheet.rows.indexOf(other.row));
        this.beside.show(sheet.editing === "" ? sheet.beside : null);
        this.rows.forEach((row, index) => this.lay(row, index === 0, sheet.open));
        this.root.replaceChildren(...this.rows.map((row) => row.section));
        if (this.beside.section !== null) this.rows[0]?.section.after(this.beside.section);
        this.beside.stands();
        this.choose(this.choice);
        scrollTo(at);
        this.stand();
        this.draw();
    }

    /** The row chosen, or the two compared: any other steps back. */
    choose(choice: Choice): void {
        const moved = choice.variant !== this.choice.variant;
        this.choice = choice;
        for (const { row, section } of this.rows) {
            const chosen = this.isChosen(row.variant);
            section.classList.toggle("chosen", chosen && this.rows.length > 1);
            section.classList.toggle("beside", row.variant === choice.beside);
            section.classList.toggle("aside", choice.beside !== null && !chosen);
            section.querySelector("button.name")?.setAttribute("aria-pressed", String(chosen));
        }
        if (moved) {
            this.goingTo = null;
            this.intoView();
        }
        this.draw();
    }

    /** What sounds from here on. */
    take(turns: readonly Turn[]): void {
        this.turns = turns;
        this.draw();
    }

    /** Chosen, or compared with the row chosen. */
    private isChosen(variant: string): boolean {
        return variant === this.choice.variant || variant === this.choice.beside;
    }

    /** The recording's sound moved, started or stopped. */
    listen(): void {
        this.beside.draw();
    }

    /** The panels round the sheet are away, and with them what is pressed on it. */
    bare(away: boolean): void {
        this.root.classList.toggle("bare", away);
    }

    /** The bars of the first row, what is written or the one try as written: the eye finds the piece's place there as the sheet comes and goes. */
    bars(): BarSeen[] {
        const first = this.rows[0];
        if (first === undefined) return [];
        const { row, strip } = first;
        const { left, top } = strip.picture.getBoundingClientRect();
        return strip.bars.map((bar, index) => {
            const line = strip.lines[bar.line]!;
            return { tick: row.bars[index]!.onset, line: bar.line, left: left + bar.left, top: top + line.y, right: left + bar.right, bottom: top + line.y + line.height };
        });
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
        const now = performance.now();
        const turn = turnAt(this.turns, this.clock.at(now));
        const sounding = turn?.variant ?? "";
        if (playing !== this.wasPlaying || sounding !== this.sounding) {
            this.wasPlaying = playing;
            this.sounding = sounding;
            for (const each of this.rows) this.button(each);
        }
        this.sound(turn?.tick ?? 0, now);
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
        const { row, strip, section, play, line, stand } = each;
        section.dataset.variant = row.variant;
        section.setAttribute("role", "group");
        section.setAttribute("aria-label", row.spoken);
        section.classList.toggle("written", first && this.rows.length > 1);
        section.classList.toggle("offer", row.offer);
        section.classList.toggle("heard", row.heard);
        const notes = element("div", "notes");
        notes.setAttribute("aria-hidden", "true");
        notes.style.width = `${strip.width + 2 * this.kit.notes}px`;
        const laid = element("div", "strip");
        laid.append(strip.picture, ...frames(row, strip, this.kit.framePad).map((box) => placed("differs", box)), ...strip.edited.map((box) => placed("edited", box)), line);
        if (first) notes.append(this.numbers(each));
        notes.append(laid);
        laid.prepend(stand.room);
        const head = headOf(row, play, { alone: this.rows.length === 1, open, beside: row.heard ? this.beside.ends() : [] }, this.pressed);
        this.button(each);
        section.replaceChildren(element("div", "mark"), head, ...chordBand(row, strip, this.kit.notes, this.pressed), notes);
    }

    /** The row's button: a pause while the row sounds. */
    private button({ row, play }: Row): void {
        const sounds = this.clock.playing && row.variant === this.sounding;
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

    /** The line at the same moment of every row that keeps time with the one that sounds; of two compared, bright in that one alone. */
    private sound(tick: number, now: number): void {
        const sounds = this.rows.find(({ row }) => row.variant === this.sounding);
        const at = sounds && soundAt(sounds.strip.anchors, sounds.strip.lines.map((line) => line.x + line.width), tick);
        const compared = this.choice.beside !== null;
        for (const { row, strip, line } of this.rows) {
            const seen = at !== null && at !== undefined && row.document === sounds?.row.document && (!compared || this.isChosen(row.variant));
            line.hidden = !seen;
            if (!seen) continue;
            line.classList.toggle("waits", compared && row.variant !== this.sounding);
            const room = strip.lines[at.line] ?? strip.lines[0]!;
            line.style.transform = `translate(${at.x}px, ${room.y}px)`;
            line.style.height = `${room.height}px`;
        }
        if (sounds && at && this.clock.playing) this.follow(sounds, at, tick, now);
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
            strip.clefs.forEach((clefs, staff) => showClef(clefs, clefInForce(clefs.map((clef) => clef.x), scrollX + stand.width), stand.signs[staff]));
        }
    }

    /** The row chosen by the shelf comes into view, between «Написано», which stands, and the sheet's foot. */
    private intoView(): void {
        const row = this.rows.find((each) => each.row.variant === this.choice.variant);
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
        else if (!this.isChosen(variant)) this.pressed({ choose: variant });
        // The name of a row chosen says that it is and does nothing.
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

/** In one movement, at once with «Уменьшение движения». */
function go(to: ScrollToOptions): void {
    scrollTo({ ...to, behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
}
