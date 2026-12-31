// The falling notes (brief 4.4.9; canvas B-08, B-08b): the keyboard at the bottom, and the place's notes coming down onto
// its keys as they sound. This puts the parts together: the notes (roll-model.ts), the sound's place between the player's
// words (fall-clock.ts), which stretch falls (fall-stretch.ts), how much is in view (fall-zoom.ts), what stands where (fall-scene.ts), the drawing
// (fall-painter.ts) and the fingers (fall-input.ts). Frames are drawn only while something moves (docs/performance.md).

import { type DragMessage, PlayheadDrag } from "../playback/playhead-drag.js";
import type { Span } from "../playback/playback-model.js";
import { THEME_CHANGED } from "../layout/theme.js";
import { ShortPress, tapSlop } from "../score/short-press.js";
import { type Heard, SoundClock } from "./fall-clock.js";
import { type EditView, type LaneEdit, LaneEditor, type NoteAsked } from "./fall-edit.js";
import { type EditedView, EditTouch } from "./fall-edit-touch.js";
import { eased, GLIDE_MS, ScaleGlide, stillness } from "./fall-glide.js";
import { FallInput, type LaneTarget, listen } from "./fall-input.js";
import { KeyLayout, type KeyRange } from "./fall-keys.js";
import { type EditedLanes, type FallLayout, FallPainter, keysAt } from "./fall-painter.js";
import { type Course, type FallScene, fallScene, laneNear } from "./fall-scene.js";
import { FallStretch, TOLD_MS } from "./fall-stretch.js";
import { FallZoom, type ZoomReport, type ZoomStep } from "./fall-zoom.js";
import { RollModel, type RollPayload } from "./roll-model.js";
import { measures, readPalette } from "./roll-palette.js";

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

/** The clock may fall back by less than this as it takes up a difference; by more, the place has begun again. */
const BACK_TICKS = 120;

export class FallingNotes implements LaneTarget, EditedView {
    private readonly painter = new FallPainter();
    private readonly clock = new SoundClock();
    private readonly zoom = new FallZoom(() => measures);
    private readonly input = new FallInput(this);
    private readonly press = new ShortPress(tapSlop);
    private readonly drag: PlayheadDrag;
    private model = RollModel.of([], []);
    private readonly editor = new LaneEditor();
    private readonly touch = new EditTouch(this.editor, this.input, this);
    /** Whether the notes' names are written on the lanes. */
    private named = true;
    private readonly stretch = new FallStretch(() => this.model);
    private layout: FallLayout | null = null;
    /** The tick at the line as the lanes were taken, and what fell then. */
    private taken: { at: number; course: Course } | null = null;
    private glide: { from: number; to: number; since: number; course: Course | null } | null = null;
    private readonly rescale = new ScaleGlide();
    /** The tick at the line as another tempo came and the furthest since, until the view is fitted to it at the next bar line. */
    private due: { since: number; furthest: number } | null = null;
    private readonly pressed = new Set<number>();
    /** The marks and the zoom last drawn and told, so that they are again only when they change. */
    private marked = "";
    private told = "";
    private frame = 0;

    constructor(private readonly root: HTMLElement, private readonly host: FallingHost) {
        this.drag = new PlayheadDrag((message) => host.drag(message));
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
        this.zoom.show(this.stretch.place());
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
     * is held.
     */
    setPassage(span: Span | null, once = false, from = span?.start ?? 0): void {
        this.input.cancel();
        this.glide = null;
        this.stretch.take(span, once, from, performance.now());
        this.clock.keepTo(span, once);
        window.setTimeout(() => this.fitKeys(), TOLD_MS);
        this.zoom.show(this.stretch.place());
        this.arrange();
    }

    position(word: Heard): void {
        this.clock.hear(word, performance.now());
        if (word.playing) {
            this.glide = null;
            this.drag.resumed();
        }
        this.fitKeys();
        this.wake();
    }

    /** The place sounds at so many ticks a second now: «Авто» fits the view to it as the next bar begins, at once while the sound stands. */
    setPace(pace: number): void {
        this.zoom.setPace(pace);
        const now = this.tickNow();
        this.due ??= { since: now, furthest: now };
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
        const at = this.tickNow();
        const course = this.courseAt(at);
        this.taken = course && { at, course };
        this.glide = null;
        this.drag.grab("black", pointer, this.clock.playing);
    }

    lead(pointer: number, down: number): void {
        if (this.taken !== null && this.scale > 0) {
            const { at, course } = this.taken;
            this.drag.move(pointer, Math.round(Math.min(Math.max(at + down / this.scale, course.from), course.span.end - 1)));
            this.wake();
        }
    }

    /** The lanes stay where the finger left them, on no grid (behavior.md, part 9). */
    release(pointer: number): void {
        this.drag.release(pointer);
        this.wake();
    }

    /** A tap on a lane brings its note's start to the line, without a sound; a finger's short one beside them all is the empty paper's (canvas BP-06), and one on a note outside the place does nothing (behavior.md, part 9). */
    tap(x: number, y: number): void {
        const { layout } = this;
        if (layout === null || this.stretch.span === null || this.scale <= 0) {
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
        if (!this.stretch.holds(lane.note.onset)) {
            return;
        }
        const from = this.tickNow();
        this.host.seek(lane.note.onset);
        // Above the place's end its start comes again: the lanes go on down to it, never back (E-fall-2).
        this.glideTo(from, lane.start);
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
        this.scaled(() => this.zoom.settle());
    }

    // MARK: Drawing

    /** Changes the keys shown as the sound leaves the place or comes into it: outside it the piece's other notes fall too (E-fall-19). */
    private fitKeys(): void {
        const now = performance.now();
        if (this.stretch.widens(this.clock.at(now), now)) {
            this.zoom.show(this.stretch.place());
            this.arrange();
        }
    }

    /** The view laid out anew: its size, the keys or the colours changed. */
    private arrange(): void {
        readPalette(this.root);
        const width = this.root.clientWidth;
        const height = this.root.clientHeight;
        const line = Math.max(0, height - measures.keyboard);
        if (width === 0 || line === 0) {
            this.layout = null;
            return;
        }
        this.zoom.resize(line);
        const keyGap = width < measures.laneHalfUnder ? measures.keyGap / 2 : measures.keyGap;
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
                if (this.due !== null && this.maySettle(this.due)) {
                    this.due = null;
                    this.scaled(() => this.zoom.fit());
                } else {
                    this.draw();
                }
            });
        }
    }

    /** Whether the view may be fitted to a tempo that came: the sound stands, or a bar or the place has begun since; never under a finger. */
    private maySettle(due: { since: number; furthest: number }): boolean {
        if (this.drag.handle !== null) {
            return false;
        }
        const now = this.tickNow();
        due.furthest = Math.max(due.furthest, now);
        return !this.clock.playing || now < due.furthest - BACK_TICKS || this.model.bars.some((bar) => bar.onset > due.since && bar.onset <= now);
    }

    /** Changes the zoom, and lets the lanes come to the new scale. */
    private scaled(change: () => void): void {
        const from = this.scale;
        change();
        this.rescale.begin(from, this.zoom.scale);
        this.arrange();
    }

    /** What falls now; `model`: other notes than those shown. */
    private scene({ line, keys }: FallLayout, model = this.editor.notes(this.model)): FallScene {
        const lane = { gap: measures.laneGap, width: LANE_WIDTH };
        const tick = this.tickNow();
        const course = this.courseAt(tick);
        return course === null ? { lanes: [], bars: [], beats: [], steps: [] }
            : fallScene(model, { ...course, tick, scale: this.scale, line, keys, lane, step: this.editor.told?.step });
    }

    private edited(layout: FallLayout): EditedLanes | null {
        const { told } = this.editor;
        return told && { ghosts: this.scene(layout, this.editor.written(this.model.bars)).lanes, was: this.editor.was, selected: told.selected, written: told.written };
    }

    /** What falls with `tick` at the line: on the way to a place tapped what fell as it began, whose next laps are past the place's end (E-fall-2). */
    private courseAt(tick: number): Course | null {
        return this.glide?.course ?? this.stretch.course(tick);
    }

    private draw(): void {
        const { layout } = this;
        if (layout === null) {
            return;
        }
        const held = this.drag.handle !== null;
        const scene = this.scene(layout);
        this.painter.drawLanes(layout, scene, this.named, this.edited(layout));
        this.drawMarks(layout, scene, held);
        if (this.stretch.span !== null && (held || this.glide !== null || this.rescale.runs() || this.clock.playing)) {
            this.wake();
        }
    }

    /** The keys the lanes touch while the sound goes or is led, and those pressed; the line held, thicker. */
    private drawMarks(layout: FallLayout, scene: FallScene, held: boolean): void {
        const marked = new Set(this.pressed);
        if (held || this.clock.playing) {
            for (const { note } of scene.lanes.filter((lane) => lane.touches)) {
                marked.add(note.pitch);
            }
        }
        const drawn = JSON.stringify([held, ...marked]);
        if (drawn !== this.marked) {
            this.marked = drawn;
            this.painter.drawMarks(layout, marked, held);
        }
    }

    // MARK: Time

    /** The tick at the line now: led by the musician, on its way to a place tapped, or the sound's. */
    private tickNow(): number {
        const now = performance.now();
        if (this.glide !== null) {
            const share = (now - this.glide.since) / GLIDE_MS;
            if (share < 1) {
                return this.glide.from + (this.glide.to - this.glide.from) * eased(share);
            }
            this.glide = null;
        }
        return this.drag.heard(this.clock.at(now));
    }

    private glideTo(from: number, to: number): void {
        this.glide = this.clock.playing || stillness() ? null : { from, to, since: performance.now(), course: this.courseAt(from) };
        this.wake();
    }
}

/** A lane's width as a share of a white key's, over a white key and a black one alike (kit rules: 0,64). */
const LANE_WIDTH = 0.64;
