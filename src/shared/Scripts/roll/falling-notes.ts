// The falling notes (brief 4.4.9; canvas B-08, B-08b): the keyboard at the bottom, and the place's notes coming down onto
// its keys as they sound. This puts the parts together: the notes (roll-model.ts), the moment at the line and the stretch that
// falls (sound-line.ts), how much is in view (fall-zoom.ts), what stands where (fall-scene.ts), the drawing
// (fall-painter.ts) and the fingers (fall-input.ts). Frames are drawn only while something moves (docs/performance.md).

import type { DragMessage } from "../playback/playhead-drag.js";
import type { Span } from "../playback/playback-model.js";
import { THEME_CHANGED } from "../layout/theme.js";
import { ShortPress, tapSlop } from "../score/short-press.js";
import type { Heard } from "./fall-clock.js";
import { type EditView, type LaneEdit, LaneEditor, type NoteAsked } from "./fall-edit.js";
import { type EditedView, EditTouch } from "./fall-edit-touch.js";
import { ScaleGlide } from "./fall-glide.js";
import { FallInput, type LaneTarget, listen } from "./fall-input.js";
import { KeyLayout, type KeyRange } from "./fall-keys.js";
import { type EditedLanes, type FallLayout, FallPainter, keysAt } from "./fall-painter.js";
import { type FallScene, fallScene, laneNear } from "./fall-scene.js";
import { TOLD_MS } from "./fall-stretch.js";
import { FallZoom, type ZoomReport, type ZoomStep } from "./fall-zoom.js";
import { RollModel, type RollPayload } from "./roll-model.js";
import { measures, readPalette } from "./roll-palette.js";
import { SoundLine } from "./sound-line.js";

/**
 * What the view tells its host: the sound led (PlayheadDrag), put at a tick, the empty paper touched (kit rules, «Скрыть
 * панели»), a key pressed or let go, what is in view; while notes are changed by hand, the one chosen (none: null) and what is asked of it.
 */
export interface FallingHost {
    drag(message: DragMessage): void;
    seek(tick: number): void;
    paper(): void;
    key(pitch: number, down: boolean): void;
    zoom(report: ZoomReport): void;
    pick(id: string | null): void;
    change(note: NoteAsked): void;
}

export class FallingNotes implements LaneTarget, EditedView {
    private readonly painter = new FallPainter();
    private readonly zoom = new FallZoom();
    private readonly input = new FallInput(this);
    private readonly press = new ShortPress(tapSlop);
    private model = RollModel.of([], []);
    private readonly editor = new LaneEditor();
    private readonly touch = new EditTouch(this.editor, this.input, this);
    /** Whether the notes' names are written on the lanes. */
    private named = true;
    /** The moment at the line and what falls with it, which the two hands' rhythm shows too (roll-rhythm.ts). */
    readonly sound: SoundLine;
    private layout: FallLayout | null = null;
    private readonly rescale = new ScaleGlide();
    private readonly pressed = new Set<number>();
    /** The marks and the zoom last drawn and told, so that they are again only when they change. */
    private marked = "";
    private told = "";
    private frame = 0;

    constructor(private readonly root: HTMLElement, private readonly host: FallingHost) {
        this.sound = new SoundLine((message) => host.drag(message), () => this.model);
        root.append(this.painter.ground, this.painter.lanes, this.painter.marks);
        this.press.follow(this.painter.marks);
        listen(this.painter.marks, this.touch);
        new ResizeObserver(() => this.arrange()).observe(root);
        document.addEventListener(THEME_CHANGED, () => this.arrange());
    }

    load(payload: RollPayload): void {
        this.input.cancel();
        this.model = RollModel.fromPayload(payload);
        this.touch.sounding(() => this.editor.came(this.model));
        this.zoom.show(this.sound.stretch.place());
        this.arrange();
    }

    /** The notes are changed by hand, as the app says; null: they are only played. */
    edit(edit: LaneEdit | null): void {
        this.touch.sounding(() => this.editor.tell(edit));
    }

    /** Writes the notes' names on the lanes, or takes them away. */
    showNames(named: boolean): void {
        this.named = named;
        this.wake();
    }

    /**
     * The stretch that falls, round and round, or `once`: a place with the repeat off, or with none chosen the piece from the cursor to its end; `from`, the
     * place's own start, later than the stretch's where the bar before it sounds too. None hides the view's notes and lets go of what
     * is held, and the next one opens with the opening's scale.
     */
    setPassage(span: Span | null, once = false, from = span?.start ?? 0): void {
        this.input.cancel();
        if (this.sound.stretch.span === null) {
            this.zoom.open();
        }
        this.sound.take(span, once, from);
        window.setTimeout(() => this.fitKeys(), TOLD_MS);
        this.zoom.show(this.sound.stretch.place());
        this.arrange();
    }

    position(word: Heard): void {
        this.sound.hear(word);
        this.fitKeys();
        this.wake();
    }

    /** The lanes stand at `tick` while the cursor is out of sight; null: at the cursor (`SoundLine.look`). */
    look(tick: number | null): void {
        this.sound.look(tick);
        this.fitKeys();
        this.wake();
    }

    step(step: ZoomStep): void {
        this.zoom.step(step);
        this.rescale.end();
        this.arrange();
    }

    // MARK: EditedView, for a note changed by hand

    editView(): EditView | null {
        const { layout } = this;
        return layout && { lanes: this.scene(layout).lanes, keys: layout.keys, scale: this.scale, line: layout.line, slop: this.slop, touch: measures.touch };
    }

    notes(): RollModel {
        return this.model;
    }

    change(note: NoteAsked): void {
        this.host.change(note);
    }

    // MARK: LaneTarget, what the fingers do

    /** The scale shown now: the zoom's, or on the way to it. */
    get scale(): number {
        return this.rescale.scale(this.zoom.scale);
    }

    get range(): KeyRange {
        return this.zoom.range;
    }

    get white(): number {
        return this.layout?.keys.white ?? 1;
    }

    get slop(): number {
        return measures.drag;
    }

    onKeys(y: number): boolean {
        return this.layout !== null && y >= this.layout.line;
    }

    keyAt(x: number, y: number): number | undefined {
        const layout = this.layout;
        if (layout === null || y < layout.line) {
            return undefined;
        }
        const keys = keysAt(layout);
        return layout.keys.keyAt(x, y < keys.top + keys.black);
    }

    key(pitch: number, down: boolean): void {
        if (down) {
            this.pressed.add(pitch);
        } else {
            this.pressed.delete(pitch);
        }
        this.host.key(pitch, down);
        this.wake();
    }

    grab(pointer: number): void {
        this.sound.grab(pointer);
    }

    lead(pointer: number, down: number): void {
        if (this.scale > 0) {
            this.sound.lead(pointer, down / this.scale);
            this.wake();
        }
    }

    /** The lanes stay where the finger left them, on no grid (behavior.md, part 9). */
    release(pointer: number): void {
        this.sound.release(pointer);
        this.wake();
    }

    /** A tap on a lane brings its note's start to the line, without a sound; a finger's short one beside them all is the empty paper's (canvas BP-06), and one on a note outside the place does nothing (behavior.md, part 9). */
    tap(x: number, y: number): void {
        const { layout } = this;
        if (layout === null || this.sound.stretch.span === null || this.scale <= 0) {
            return;
        }
        const lane = laneNear(this.scene(layout).lanes, x, y, measures.laneReach);
        const picked = this.editor.told?.selected ?? null;
        if (lane === undefined) {
            if (picked !== null) {
                this.host.pick(null);
            } else if (this.press.wasTap()) {
                this.host.paper();
            }
            return;
        }
        if (this.editor.told !== null) {
            this.host.pick(lane.note.id);
            return;
        }
        if (!this.sound.stretch.holds(lane.note.onset)) {
            return;
        }
        // Above the place's end its start comes again: the lanes go on down to it, never back (E-fall-2).
        this.sound.glideTo(lane.start);
        this.host.seek(lane.note.onset);
        this.wake();
    }

    pinchTime(scale: number): void {
        this.zoom.scaleTo(scale);
        this.rescale.end();
        this.arrange();
    }

    pinchKeys(from: KeyRange, octaves: number, by: number): void {
        this.zoom.keysTo(octaves, from, by);
        this.arrange();
    }

    pinched(): void {
        const from = this.scale;
        this.zoom.settle();
        this.rescale.begin(from, this.zoom.scale);
        this.arrange();
    }

    // MARK: Drawing

    /** Changes the keys shown as the sound leaves the place or comes into it: outside it the piece's other notes fall too (E-fall-19). */
    private fitKeys(): void {
        if (this.sound.widens()) {
            this.zoom.show(this.sound.stretch.place());
            this.arrange();
        }
    }

    /** The view laid out anew: its size, the keys or the colours changed. */
    private arrange(): void {
        readPalette(this.root);
        const width = this.root.clientWidth;
        const height = this.root.clientHeight;
        const keyGap = width < measures.laneHalfUnder ? measures.keyGap / 2 : measures.keyGap;
        const line = Math.max(0, height - keysHeight(height) - keyGap);
        if (width === 0 || line === 0) {
            this.layout = null;
            return;
        }
        this.zoom.resize(line);
        this.layout = { width, height, line, keyGap, keys: new KeyLayout(this.zoom.range, 0, width) };
        this.painter.drawGround(this.layout);
        this.marked = "";
        this.draw();
        const report = this.zoom.report();
        const told = JSON.stringify(report);
        if (report !== null && told !== this.told) {
            this.told = told;
            this.host.zoom(report);
        }
    }

    /** What is in view told again, after the host showed something else in the lanes' place. */
    tellAgain(): void {
        this.told = "";
        this.arrange();
    }

    wake(): void {
        if (this.frame === 0) {
            this.frame = requestAnimationFrame(() => {
                this.frame = 0;
                this.draw();
            });
        }
    }

    /** What falls now; `model`: other notes than those shown. */
    private scene({ line, keys }: FallLayout, model = this.editor.notes(this.model)): FallScene {
        const lane = { gap: measures.laneGap, width: LANE_WIDTH };
        const tick = this.sound.tick();
        const course = this.sound.course(tick);
        return course === null ? { lanes: [], bars: [], eighths: [], steps: [] }
            : fallScene(model, { ...course, tick, scale: this.scale, line, keys, lane, step: this.editor.told?.step });
    }

    private edited(layout: FallLayout): EditedLanes | null {
        const { told } = this.editor;
        return told && { ghosts: this.scene(layout, this.editor.written(this.model.bars)).lanes, was: this.editor.was, selected: told.selected, written: told.written };
    }

    private draw(): void {
        const { layout } = this;
        if (layout === null) {
            return;
        }
        const { held } = this.sound;
        const scene = this.scene(layout);
        this.painter.drawLanes(layout, scene, this.named, this.edited(layout));
        this.drawMarks(layout, scene, held);
        if (this.sound.moves || this.rescale.runs()) {
            this.wake();
        }
    }

    /** The keys the lanes touch while the sound goes or is led, and those pressed; the line held, thicker. */
    private drawMarks(layout: FallLayout, scene: FallScene, held: boolean): void {
        const marked = new Set(this.pressed);
        if (held || this.sound.playing) {
            for (const { note } of scene.lanes.filter((lane) => lane.touches)) {
                marked.add(note.pitch);
            }
        }
        const { away } = this.sound;
        const drawn = JSON.stringify([held, away, ...marked]);
        if (drawn !== this.marked) {
            this.marked = drawn;
            this.painter.drawMarks(layout, marked, { held, away });
        }
    }
}

/** How high the keys are in a view so high (canvas IN-05 to IN-11). */
function keysHeight(height: number): number {
    return Math.min(measures.keysMost, Math.max(measures.keysLeast, Math.round(height * measures.keysShare)));
}

/** A lane's width as a share of a white key's, over a white key and a black one alike (kit rules: 0,64). */
const LANE_WIDTH = 0.64;
