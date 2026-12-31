// The place in the piece's recording, under what is written on the draft's sheet (canvas DR-12, B-36; brief 4.10.8): its sound as a
// wave between two edges the musician sets, or, where its notes are recognised, those as a row of the sheet with this one's
// buttons. It is no try. Swift reads the levels and plays; this draws them and tells what is pressed.
import { opening } from "./draft-head.js";
import { element } from "./draft-elements.js";
import type { Clock, SheetPress } from "./draft-sheet.js";
import { clock as spokenAt, type Edge, moved, outrun, shareOf, STEP_MS, type Stretch } from "./draft-stretch.js";

export interface BesideRow {
    title: string;
    /** The stretch, «0:00–0:19», or why there is none. */
    detail: string;
    spoken: string;
    play: string;
    pause: string;
    /** Its recognised notes show, as a row of the sheet that has this one's buttons. */
    notes: boolean;
    /** The names of the switch and of its two sides. */
    views: { name: string; sound: string; notes: string };
    /** Notes of a recording are Pro's, said while they are not recognised yet; else empty. */
    pro: string;
    /** «Открыть запись». */
    open: string;
    /** «Выбрать участок»; empty once there is a stretch, or no sound to choose from. */
    pick: string;
    /** How loud the recording is along what is shown of it, from 0 to 1; empty while it is not read. */
    wave: number[];
    /** What of the recording is shown, in ms. */
    shown: Stretch;
    stretch: Stretch | null;
    /** The names of the edges, and of the buttons that move the one touched. */
    edges: { from: string; to: string; earlier: string; later: string };
}

export class DraftBeside {
    /** The row on the sheet while the sound shows; null without a recording, or with its notes in the row's place. */
    section: HTMLElement | null = null;
    private row: BesideRow | null = null;
    private stretch: Stretch | null = null;
    /** The changes of it told and not answered yet. */
    private told: Stretch[] = [];
    private readonly line = element("div", "sound");
    private readonly play = element("button", "play");
    private readonly handles = { from: element("button", "edge"), to: element("button", "edge") };
    private readonly outside = { from: element("div", "outside"), to: element("div", "outside") };
    private readonly nudge = element("div", "nudge");
    private readonly detail = element("span", "detail");
    /** The edge whose buttons show. */
    private touched: Edge | null = null;
    private frame = 0;
    /** The edge the reader was on as the row was drawn anew. */
    private focused: HTMLElement | null = null;

    constructor(private readonly clock: Clock, private readonly pressed: (press: SheetPress) => void) {
        this.play.addEventListener("click", () => this.pressed({ beside: "play" }));
        for (const edge of ["from", "to"] as const) this.wire(edge);
        for (const by of [-STEP_MS, STEP_MS]) {
            const button = element("button", by < 0 ? "earlier" : "later");
            button.addEventListener("click", () => this.step(this.touched, by));
            this.nudge.append(button);
        }
    }

    show(row: BesideRow | null): void {
        this.row = row;
        this.focused = Object.values(this.handles).find((handle) => handle === document.activeElement) ?? null;
        this.section = null;
        if (row === null || row.stretch === null) this.touched = null;
        if (row === null || row.notes) return;
        if (!outrun(this.told, row.stretch)) {
            this.stretch = row.stretch;
            this.told = [];
        }
        this.section = element("section", "row beside");
        this.section.setAttribute("role", "group");
        this.section.setAttribute("aria-label", row.spoken);
        const head = element("div", "head");
        const name = element("span", "name");
        name.textContent = row.title;
        this.detail.textContent = row.detail;
        this.play.hidden = row.stretch === null;
        head.append(this.play, name, this.detail, element("span", "between"), ...this.ends());
        this.section.append(head, row.pick === "" ? this.wave(row) : this.pick(row));
        this.draw();
    }

    /** The row is on the sheet again: VoiceOver stays on the edge it moves. */
    stands(): void {
        this.focused?.focus({ preventScroll: true });
    }

    /** The switch between the sound and the notes, and «Открыть запись». */
    ends(): HTMLElement[] {
        const { row } = this;
        if (row === null) return [];
        const both = element("div", "views");
        both.setAttribute("role", "group");
        both.setAttribute("aria-label", row.views.name);
        for (const view of ["sound", "notes"] as const) {
            const button = element("button", view === "notes" ? "view noted" : "view");
            const pro = view === "notes" ? row.pro : "";
            button.setAttribute("aria-label", [row.views[view], pro].filter(Boolean).join(", "));
            button.setAttribute("aria-pressed", String(row.notes === (view === "notes")));
            if (pro !== "") button.append(Object.assign(element("span", "pro"), { textContent: pro }));
            button.addEventListener("click", () => this.pressed({ beside: view }));
            both.append(button);
        }
        return [both, opening(row.open, () => this.pressed({ beside: "open" }))];
    }

    /** Draws where the sound is, and goes on doing so while it plays. */
    draw(): void {
        cancelAnimationFrame(this.frame);
        const { row, stretch } = this;
        if (row === null || this.section === null) return;
        const { playing } = this.clock;
        this.play.classList.toggle("sounds", playing);
        this.play.setAttribute("aria-label", playing ? row.pause : row.play);
        const at = this.clock.at(performance.now());
        this.line.hidden = stretch === null || at < stretch.from || at > stretch.to;
        this.line.style.left = `${shareOf(at, row.shown) * 100}%`;
        if (playing) this.frame = requestAnimationFrame(() => this.draw());
    }

    private pick(row: BesideRow): HTMLElement {
        const button = element("button", "pick");
        button.textContent = row.pick;
        button.addEventListener("click", () => this.pressed({ beside: "pick" }));
        const room = element("div", "wave");
        room.append(button);
        return room;
    }

    private wave(row: BesideRow): HTMLElement {
        const room = element("div", "wave");
        room.append(drawn(row.wave));
        if (row.wave.length === 0 || this.stretch === null) return room;
        const [earlier, later] = this.nudge.children;
        earlier!.setAttribute("aria-label", row.edges.earlier);
        later!.setAttribute("aria-label", row.edges.later);
        room.append(this.outside.from, this.outside.to, this.line, this.handles.from, this.handles.to, this.nudge);
        this.place();
        return room;
    }

    // MARK: The edges

    private wire(edge: Edge): void {
        const handle = this.handles[edge];
        handle.setAttribute("role", "slider");
        let dragged = false;
        handle.addEventListener("pointerdown", (event) => {
            dragged = false;
            handle.setPointerCapture(event.pointerId);
        });
        handle.addEventListener("pointermove", (event) => {
            const room = handle.parentElement?.getBoundingClientRect();
            if (!handle.hasPointerCapture(event.pointerId) || room === undefined || this.row === null || this.stretch === null) return;
            const { shown } = this.row;
            const next = moved(this.stretch, edge, shown.from + ((event.clientX - room.left) / room.width) * (shown.to - shown.from), shown);
            // A finger that only rests on it does not move it.
            if (!dragged && Math.abs(next[edge] - this.stretch[edge]) < STEP_MS) return;
            dragged = true;
            this.stretch = next;
            this.place();
        });
        handle.addEventListener("pointerup", () => {
            if (dragged) return this.tell();
            this.touched = this.touched === edge ? null : edge;
            this.place();
        });
        // Taken by the system: the edge is back where it was.
        handle.addEventListener("pointercancel", () => {
            this.stretch = this.row?.stretch ?? null;
            this.place();
        });
        // VoiceOver moves a slider by the arrows of a keyboard.
        handle.addEventListener("keydown", (event) => {
            const by = { ArrowLeft: -STEP_MS, ArrowDown: -STEP_MS, ArrowRight: STEP_MS, ArrowUp: STEP_MS }[event.key];
            if (by === undefined) return;
            event.preventDefault();
            this.step(edge, by);
        });
    }

    private step(edge: Edge | null, by: number): void {
        if (edge === null || this.row === null || this.stretch === null) return;
        const next = moved(this.stretch, edge, this.stretch[edge] + by, this.row.shown);
        if (next[edge] === this.stretch[edge]) return;
        this.stretch = next;
        this.place();
        this.tell();
    }

    private tell(): void {
        if (this.stretch === null) return;
        this.told.push(this.stretch);
        this.pressed({ stretch: this.stretch });
    }

    /** The edges, what is outside them and the buttons of the one touched, where the stretch is now. */
    private place(): void {
        const { row, stretch, touched } = this;
        if (row === null || stretch === null) return;
        const [from, to] = [shareOf(stretch.from, row.shown) * 100, shareOf(stretch.to, row.shown) * 100];
        this.outside.from.style.width = `${from}%`;
        this.outside.to.style.width = `${100 - to}%`;
        for (const edge of ["from", "to"] as const) {
            const handle = this.handles[edge];
            handle.style.left = `${edge === "from" ? from : to}%`;
            handle.classList.toggle("touched", touched === edge);
            handle.setAttribute("aria-label", row.edges[edge]);
            handle.setAttribute("aria-valuemin", String(row.shown.from));
            handle.setAttribute("aria-valuemax", String(row.shown.to));
            handle.setAttribute("aria-valuenow", String(stretch[edge]));
            handle.setAttribute("aria-valuetext", spokenAt(stretch[edge]));
        }
        this.nudge.hidden = touched === null;
        // On the side of the edge the stretch is on, so that they never leave the sheet.
        this.nudge.style.left = touched === "from" ? `${from}%` : "";
        this.nudge.style.right = touched === "to" ? `${100 - to}%` : "";
        if (stretch !== row.stretch) this.detail.textContent = `${spokenAt(stretch.from)}–${spokenAt(stretch.to)}`;
    }
}

/** The levels as one line of strokes, as wide as its room. */
function drawn(levels: number[]): SVGSVGElement {
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("viewBox", `0 -1 ${Math.max(1, levels.length)} 2`);
    svg.setAttribute("preserveAspectRatio", "none");
    svg.setAttribute("aria-hidden", "true");
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute("d", levels.map((level, index) => `M${index + 0.5} ${-Math.max(level, LEAST)}V${Math.max(level, LEAST)}`).join(""));
    svg.append(path);
    return svg;
}

/** A silent moment is a dot. */
const LEAST = 0.01;
