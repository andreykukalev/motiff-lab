// What stands at the line of the sound (behavior.md, part 9): the player's place between its words (fall-clock.ts), the one
// the musician leads it to, or the one it is on its way to after a tap, and the stretch that comes to the line with it
// (fall-stretch.ts). The falling notes and the two hands' rhythm show the same moment, so SoundLine is the one owner of it
// for both; how far a finger's way is in ticks is the view's to say.

import { type DragMessage, PlayheadDrag } from "../playback/playhead-drag.js";
import type { Span } from "../playback/playback-model.js";
import { type Heard, SoundClock } from "./fall-clock.js";
import { eased, GLIDE_MS, stillness } from "./fall-glide.js";
import type { Course } from "./fall-scene.js";
import { FallStretch } from "./fall-stretch.js";
import type { RollModel } from "./roll-model.js";

export class SoundLine {
    readonly stretch: FallStretch;
    private readonly clock = new SoundClock();
    private readonly drag: PlayheadDrag;
    /** The tick at the line as it was taken, and what came then. */
    private taken: { at: number; course: Course } | null = null;
    /** Where the lines of the notes on the screen begin, while the cursor is on none of them (`look`). */
    private looked: number | null = null;
    private glide: { from: number; to: number; since: number; course: Course | null } | null = null;

    /** `led` is told where the musician leads the sound; `model`, the notes it goes through. */
    constructor(led: (message: DragMessage) => void, model: () => RollModel) {
        this.drag = new PlayheadDrag(led);
        this.stretch = new FallStretch(model);
    }

    get playing(): boolean {
        return this.clock.playing;
    }

    /** Whether the musician leads the sound now. */
    get held(): boolean {
        return this.drag.handle !== null;
    }

    /** Whether the lanes show what stands on the screen, not the cursor's moment: their line is not the cursor then. */
    get away(): boolean {
        return this.looked !== null && !this.playing;
    }

    /** Whether the next frame shows another moment: there is a stretch, and the sound goes, is led or is on its way. */
    get moves(): boolean {
        return this.stretch.span !== null && (this.held || this.glide !== null || this.clock.playing);
    }

    /** Another stretch, or none (`FallingNotes.setPassage`); a finger that leads the former one lets go of it. */
    take(span: Span | null, once: boolean, from: number): void {
        this.glide = null;
        this.taken = null;
        this.drag.release();
        this.stretch.take(span, once, from, performance.now());
        this.clock.keepTo(span, once);
    }

    /** The musician scrolled the cursor out of sight: the lanes stand at `tick` till the sound goes on or is led from there; null: at the cursor again (behavior.md, 4.4.9). */
    look(tick: number | null): void {
        this.looked = tick;
    }

    hear(word: Heard): void {
        this.clock.hear(word, performance.now());
        if (word.playing) {
            this.glide = null;
            this.drag.resumed();
        }
    }

    /** Whether other keys are to be shown where the sound stands now (`FallStretch.widens`). */
    widens(): boolean {
        const now = performance.now();
        return this.stretch.widens(this.standing(now), now);
    }

    /** The tick at the line now: led by the musician, on its way to a place tapped, or the sound's. */
    tick(): number {
        const now = performance.now();
        if (this.glide !== null) {
            const share = (now - this.glide.since) / GLIDE_MS;
            if (share < 1) {
                return this.glide.from + (this.glide.to - this.glide.from) * eased(share);
            }
            this.glide = null;
        }
        return this.standing(now);
    }

    private standing(now: number): number {
        return this.away && this.looked !== null ? this.looked : this.drag.heard(this.clock.at(now));
    }

    /** What comes with `tick` at the line: on the way to a place tapped what came as it began, whose next laps are past the place's end (E-fall-2). */
    course(tick: number): Course | null {
        return this.glide?.course ?? this.stretch.course(tick);
    }

    grab(pointer: number): void {
        const at = this.tick();
        const course = this.course(at);
        this.taken = course && { at, course };
        this.glide = null;
        this.drag.grab("black", pointer, this.clock.playing);
    }

    /** Led by `ticks` from where it was taken, never outside what comes to the line. */
    lead(pointer: number, ticks: number): void {
        if (this.taken !== null) {
            const { at, course } = this.taken;
            this.looked = null;
            this.drag.move(pointer, Math.round(Math.min(Math.max(at + ticks, course.from), course.span.end - 1)));
        }
    }

    /** It stays where the finger left it, on no grid (behavior.md, part 9). */
    release(pointer: number): void {
        this.drag.release(pointer);
    }

    /** On to `to`, past the stretch's end in its next lap: seen on its way while the sound stands. */
    glideTo(to: number): void {
        const from = this.tick();
        this.looked = null;
        this.glide = this.clock.playing || stillness() ? null : { from, to, since: performance.now(), course: this.course(from) };
    }
}
