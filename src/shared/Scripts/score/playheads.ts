// The sound's cursor on the score (kit «Полка», «Курсор звука, место и что звучит», 17.12, C-01…C-08; brief 6.8.4): one
// line across the system at the position of the playback model (Scripts/playback/playback-model.ts, viewOf's `black`),
// the same while it stands, plays and is held, itself its handle, which the pen, a finger or the mouse drags (#495 UX-08,
// playhead-grab.ts). The model's second, «blue» playhead held to the selection is not drawn: the place and what sounds are
// shown by their fills (selection-place-draw.ts, ipad-page/page-lead-bar.ts), never by a second line (17.12). The look,
// the head and the words beside it while it is held, are the page's stylesheet's (Web/score.css `.ph-black`).

import type { Handle } from "../playback/playback-model.js";
import type { Playhead } from "./score-geometry.js";

/** Where the cursor goes this frame, in ticks; null hides it. */
export interface PlayheadPlaces {
    global: number | null;
    /** Whether the player holds the cursor (its line, or a long press on the notes): drawn wider, with its words. */
    held?: boolean;
    /** The words beside the cursor while it is held («такт 11 · проходимые ноты звучат»), the app's (Swift's) own. */
    words?: string;
}

/** The cursor's line, its class while it is held, and its words while it is held; the same cursor playing or paused (kit 17.12). */
export const BLACK_CLASS = "ph-black";
export const HELD_CLASS = "held";
const RAISED_CLASS = "raised";
const WORDS_CLASS = "words";

/** What the cursor needs from the score view. */
export interface PlayheadsHost {
    /** Where a tick sounds on screen: across its bar and the system's staves. */
    at(tick: number): Playhead | undefined;
    /** How far over its place the head goes, in pixels, where it would lie on what is printed there; 0 without it. */
    rise?(at: Playhead): number;
    /** A press on the cursor's line; without it the line takes no press. */
    grab?(handle: Handle, event: PointerEvent): void;
}

/**
 * The cursor's handle where it is on screen, in the client's pixels: its centre, and the top and bottom of the stretch
 * down which it takes a press, the line's whole length (itself its handle, v1.11).
 */
export interface Grip {
    handle: Handle;
    x: number;
    y: number;
    top: number;
    bottom: number;
}

/** The cursor drawn over one score. */
export class ScorePlayheadMarks {
    /** The cursor's line across the staves, itself its handle. */
    private black: HTMLElement | null = null;
    /** The words beside it while it is held. */
    private words: HTMLElement | null = null;
    /** The top of the staves the line last crossed, in the host's pixels (`at`): above it the line is its head. */
    private staves = -Infinity;
    /** How far over its place the head is, in pixels. */
    private raised = 0;

    constructor(
        private readonly host: HTMLElement,
        private readonly owner: PlayheadsHost,
    ) {}

    /** Draws the cursor; returns where it is, for the score to follow and to say when it is out of sight. */
    place(places: PlayheadPlaces): Playhead | undefined {
        const at = places.global === null ? undefined : this.owner.at(places.global);
        if (at === undefined) {
            this.hide();
            return undefined;
        }
        const held = places.held === true;
        this.staves = at.top;
        const black = (this.black ??= blackMark(this.grabber("black")));
        show(this.host, black);
        transform(black, at.x - 1, at.top);
        height(black, at.bottom - at.top);
        black.classList.toggle(HELD_CLASS, held);
        this.raise(black, held ? 0 : this.owner.rise?.(at) ?? 0);
        // Only while the page holds it, not until the app takes its words back (E-pagecursor-1).
        this.placeWords(black, held ? places.words ?? "" : "");
        return at;
    }

    hide(): void {
        this.black?.classList.remove(HELD_CLASS);
        if (this.black !== null) {
            this.black.hidden = true;
        }
    }

    /**
     * Whether a press on the line at `y`, in the host's pixels (as `at` places it), is on its head: above the staves, where
     * score.css draws the head (`.ph-black::after`) in a touch target centred on it (`.ph-black.grip::before`), never on
     * the staves themselves (E-pagecursor-6). There the Pencil takes the cursor in Select too (SEL-02, page-playheads.ts).
     */
    onHead(y: number): boolean {
        return this.black !== null && !this.black.hidden && y < this.staves;
    }

    /** The cursor's line from its top to its bottom while it shows, for the iPad to leave a touch near it to it. */
    grips(): Grip[] {
        const black = this.black;
        if (black === null || black.hidden || !black.isConnected) {
            return [];
        }
        const box = black.getBoundingClientRect();
        return [{ handle: "black", x: box.left + box.width / 2, y: box.top + box.height / 2, top: box.top, bottom: box.bottom }];
    }

    dispose(): void {
        this.hide();
        this.black?.remove();
    }

    /** Its head goes `by` pixels over its place, and the line ends at the staves then, so neither lies on what is between. */
    private raise(black: HTMLElement, by: number): void {
        if (by !== this.raised) {
            this.raised = by;
            black.classList.toggle(RAISED_CLASS, by > 0);
            black.style.setProperty("--rise", `${by}px`);
        }
    }

    /** The words beside the held cursor, made on first use; none hides them. */
    private placeWords(black: HTMLElement, said: string): void {
        if (said === "" && this.words === null) {
            return;
        }
        const words = (this.words ??= overlayMark(WORDS_CLASS));
        if (words.parentElement !== black) {
            black.append(words);
        }
        if (words.textContent !== said) {
            words.textContent = said;
        }
        words.hidden = said === "";
    }

    /** What a press on the line does: the host's grab, or nothing when the host takes none. */
    private grabber(handle: Handle): ((event: PointerEvent) => void) | null {
        const owner = this.owner;
        return owner.grab === undefined ? null : (event) => owner.grab?.(handle, event);
    }
}

/** The cursor's line, itself the handle when the host grabs. */
function blackMark(grab: ((event: PointerEvent) => void) | null): HTMLElement {
    const line = overlayMark(BLACK_CLASS);
    if (grab !== null) {
        // The iPad's score.css gives it a touch target and keeps the page still there.
        line.classList.add("grip");
        line.addEventListener("pointerdown", grab);
    }
    return line;
}

/**
 * A mark over the score that takes no press and is not read out (VoiceOver has the cursor's and the place's words from
 * Swift), hidden until it is placed: the one helper of the cursor's marks, the page's line and wash (page-playheads.ts)
 * and the bar before the place (page-lead-bar.ts).
 */
export function overlayMark(className: string): HTMLElement {
    const element = document.createElement("span");
    element.className = className;
    element.setAttribute("aria-hidden", "true");
    element.hidden = true;
    return element;
}

function show(host: HTMLElement, element: HTMLElement): void {
    if (element.parentElement !== host) {
        host.append(element);
    }
    element.hidden = false;
}

/** Moved by a transform on a layer of its own, so the page under it is not painted again on every frame (testing item 31). */
function transform(element: HTMLElement, x: number, y: number): void {
    const value = `translate(${x}px, ${y}px)`;
    if (element.style.transform !== value) {
        element.style.transform = value;
    }
}

function height(element: HTMLElement, pixels: number): void {
    const value = `${pixels}px`;
    if (element.style.height !== value) {
        element.style.height = value;
    }
}
