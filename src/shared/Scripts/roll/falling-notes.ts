// The falling notes (brief 4.4.9; canvas B-08, B-08b): the keyboard at the bottom, and the place's notes coming down onto
// its keys as they sound. This puts the parts together: the notes (roll-model.ts), the sound's place between the player's
// words (fall-clock.ts), how much is in view (fall-zoom.ts), what stands where (fall-scene.ts), the drawing
// (fall-painter.ts) and the fingers (fall-input.ts). Frames are drawn only while something moves (docs/performance.md).

import { barOf, type DragMessage, PlayheadDrag, snapTick } from "../playback/playhead-drag.js";
import type { Span } from "../playback/playback-model.js";
import { THEME_CHANGED } from "../layout/theme.js";
import { ShortPress, tapSlop } from "../score/short-press.js";
import { type Heard, SoundClock } from "./fall-clock.js";
import { FallInput, type LaneTarget } from "./fall-input.js";
import { KeyLayout, type KeyRange } from "./fall-keys.js";
import { type FallLayout, FallPainter, keysAt } from "./fall-painter.js";
import { type FallScene, fallScene } from "./fall-scene.js";
import { FallZoom, type Place, type ZoomReport, type ZoomStep } from "./fall-zoom.js";
import { RollModel, type RollPayload } from "./roll-model.js";
import { measures, readPalette } from "./roll-palette.js";

/**
 * What the view tells its host: the sound led (PlayheadDrag), put at a tick, the empty paper touched (kit rules, «Скрыть
 * панели»), a key pressed or let go, what is in view.
 */
export interface FallingHost {
    drag(message: DragMessage): void;
    seek(tick: number): void;
    paper(): void;
    key(pitch: number, down: boolean): void;
    zoom(report: ZoomReport): void;
}

/** How long the lanes take to a place tapped while the sound stands, and to another scale, in ms; none under Reduce Motion. */
const GLIDE_MS = 200;
/** The clock may fall back by less than this as it takes up a difference; by more, the place has begun again. */
const BACK_TICKS = 120;

export class FallingNotes implements LaneTarget {
    private readonly painter = new FallPainter();
    private readonly clock = new SoundClock();
    private readonly zoom = new FallZoom(() => measures);
    private readonly input = new FallInput(this);
    private readonly press = new ShortPress(tapSlop);
    private readonly drag: PlayheadDrag;
    private model = RollModel.fromPayload({ ids: [], notes: [], bars: [] });
    private names: ReadonlyMap<string, string> = new Map();
    private span: Span | null = null;
    /** The stretch falls once: no place is chosen, and the piece goes on to its end. */
    private once = false;
    private layout: FallLayout | null = null;
    /** The tick at the line as the lanes were taken. */
    private takenAt = 0;
    private glide: { from: number; to: number; since: number } | null = null;
    /** The scale on its way from the one shown before. */
    private rescale: { from: number; since: number } | null = null;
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
        this.listen(this.painter.marks);
        new ResizeObserver(() => this.arrange()).observe(root);
        document.addEventListener(THEME_CHANGED, () => this.arrange());
    }

    load(payload: RollPayload): void {
        this.input.cancel();
        this.model = RollModel.fromPayload(payload);
        this.zoom.show(this.placeOf(this.span));
        this.arrange();
    }

    /** The names written beside lanes, by their notes' ids: the reference notes' (brief 4.5.9). */
    setNames(names: ReadonlyMap<string, string>): void {
        this.names = names;
        this.wake();
    }

    /**
     * The stretch that falls, round and round, or `once` where no place is chosen: from the cursor to the piece's end. None
     * hides the view's notes and lets go of what is held.
     */
    setPassage(span: Span | null, once = false): void {
        this.input.cancel();
        this.glide = null;
        this.span = span;
        this.once = once;
        this.clock.repeat(span === null || once ? { start: 0, end: 0 } : span);
        this.zoom.show(this.placeOf(span));
        this.arrange();
    }

    position(word: Heard): void {
        this.clock.hear(word, performance.now());
        if (word.playing) {
            this.glide = null;
            this.drag.resumed();
        }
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
        this.rescale = null;
        this.arrange();
    }

    // MARK: LaneTarget, what the fingers do

    /** The scale shown now: the zoom's, or on the way to it. */
    get scale(): number {
        const { rescale, zoom } = this;
        const share = rescale === null ? 1 : (performance.now() - rescale.since) / GLIDE_MS;
        return rescale === null || share >= 1 ? zoom.scale : rescale.from + (zoom.scale - rescale.from) * eased(share);
    }

    get range(): KeyRange {
        return this.zoom.range;
    }

    get white(): number {
        return this.layout?.keys.white ?? 1;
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
        this.takenAt = this.tickNow();
        this.glide = null;
        this.drag.grab("black", pointer, this.clock.playing);
    }

    lead(pointer: number, down: number): void {
        if (this.span !== null && this.scale > 0) {
            const tick = this.takenAt + down / this.scale;
            this.drag.move(pointer, Math.round(Math.min(Math.max(tick, this.span.start), this.span.end - 1)));
            this.wake();
        }
    }

    release(pointer: number): void {
        const from = this.tickNow();
        const to = this.snapped(from);
        this.drag.move(pointer, to);
        this.drag.release(pointer);
        this.glideTo(from, to);
    }

    /** A tap on a lane puts the sound where it is; a finger's short one beside them all is the empty paper's (canvas BP-06). */
    tap(x: number, y: number): void {
        const { layout, span } = this;
        if (layout === null || span === null || this.scale <= 0) {
            return;
        }
        if (!this.onLane(layout, x, y)) {
            if (this.press.wasTap()) {
                this.host.paper();
            }
            return;
        }
        const from = this.tickNow();
        const touched = from + (layout.line - y) / this.scale;
        // Above the place's end its start comes again: the lanes go on down to it, never back (E-fall-2).
        const laps = Math.floor((touched - span.start) / (span.end - span.start)) * (span.end - span.start);
        const to = this.snapped(touched - laps);
        this.host.seek(to);
        this.glideTo(from, to + laps);
    }

    pinchTime(scale: number): void {
        this.zoom.scaleTo(scale);
        this.rescale = null;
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

    /** The place in the notes, for the zoom; the pitches of those that sound in it. */
    private placeOf(span: Span | null): Place | null {
        if (span === null || span.end <= span.start) {
            return null;
        }
        const inside = this.model.inRange(span.start, span.end).map((index) => this.model.notes[index]).filter((note) => note.onset >= span.start);
        const pitches = inside.map((note) => note.pitch);
        const bars = this.model.bars.filter((bar) => bar.end > span.start && bar.onset < span.end);
        return {
            span,
            barTicks: Math.max(1, ...bars.map((bar) => bar.end - bar.onset)),
            lowest: pitches.length > 0 ? Math.min(...pitches) : 60,
            highest: pitches.length > 0 ? Math.max(...pitches) : 60,
            once: this.once,
        };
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

    private wake(): void {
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
        this.rescale = from === this.zoom.scale || from === 0 || stillness() ? null : { from, since: performance.now() };
        this.arrange();
    }

    /** What falls now. */
    private scene({ line, keys }: FallLayout): FallScene {
        const lane = { gap: measures.laneGap, width: LANE_WIDTH };
        return this.span === null
            ? { lanes: [], bars: [], beats: [] }
            : fallScene(this.model, { span: this.span, once: this.once, tick: this.tickNow(), scale: this.scale, line, keys, lane });
    }

    /** Whether a point is a lane's, with the slack round it. */
    private onLane(layout: FallLayout, x: number, y: number): boolean {
        const reach = measures.laneReach;
        return this.scene(layout).lanes.some((lane) =>
            x >= lane.left - reach && x <= lane.left + lane.width + reach && y >= lane.top - reach && y <= lane.bottom + reach);
    }

    private draw(): void {
        const { layout, span } = this;
        if (layout === null) {
            return;
        }
        const held = this.drag.handle !== null;
        const scene = this.scene(layout);
        this.painter.drawLanes(layout, scene, this.names);
        this.drawMarks(layout, scene, held);
        if (this.rescale !== null && performance.now() - this.rescale.since >= GLIDE_MS) {
            this.rescale = null;
        }
        if (span !== null && (held || this.glide !== null || this.rescale !== null || this.clock.playing)) {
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

    private snapped(tick: number): number {
        const bars = this.model.bars.map((bar) => ({ start: bar.onset, end: bar.end }));
        const bar = barOf(bars, tick);
        return bar === undefined ? Math.round(tick) : snapTick(tick, bar, this.span, this.model.onsets);
    }

    private glideTo(from: number, to: number): void {
        this.glide = this.clock.playing || stillness() ? null : { from, to, since: performance.now() };
        this.wake();
    }

    private listen(surface: HTMLCanvasElement): void {
        const at = (event: PointerEvent) => {
            const box = surface.getBoundingClientRect();
            return { id: event.pointerId, x: event.clientX - box.left, y: event.clientY - box.top };
        };
        this.press.follow(surface);
        surface.addEventListener("pointerdown", (event) => {
            surface.setPointerCapture(event.pointerId);
            this.input.down(at(event));
        });
        surface.addEventListener("pointermove", (event) => this.input.move(at(event)));
        surface.addEventListener("pointerup", (event) => this.input.up(at(event)));
        surface.addEventListener("pointercancel", (event) => this.input.up(at(event), true));
    }
}

/** How far a glide has come at a share of its time: fast first, then slower. */
function eased(share: number): number {
    return 1 - (1 - share) ** 3;
}

function stillness(): boolean {
    return matchMedia("(prefers-reduced-motion: reduce)").matches;
}

/** A lane's width as a share of a white key's, over a white key and a black one alike (kit rules: 0,64). */
const LANE_WIDTH = 0.64;
