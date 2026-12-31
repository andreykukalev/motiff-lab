// The pointers of the falling notes while a note is changed by hand: the note chosen has them first, the lanes and keys
// (fall-input.ts) those it does not take, and the key a note is led to sounds as if pressed.

import type { EditView, LaneEditor, NoteAsked } from "./fall-edit.js";
import type { FallInput, Hears, Pointer } from "./fall-input.js";
import type { RollModel } from "./roll-model.js";

/** What the pointers need of the view. */
export interface EditedView {
    /** The lanes to take a note from; null before the view has a size. */
    editView(): EditView | null;
    onKeys(y: number): boolean;
    /** The notes as the app gave them. */
    notes(): RollModel;
    key(pitch: number, down: boolean): void;
    change(note: NoteAsked): void;
    tap(x: number, y: number): void;
    wake(): void;
}

export class EditTouch implements Hears {
    constructor(private readonly editor: LaneEditor, private readonly input: FallInput, private readonly view: EditedView) {}

    down(pointer: Pointer): void {
        if (!this.view.onKeys(pointer.y)) {
            if (this.editor.pointer !== null) {
                const first = this.editor.giveBack();
                if (first === null) {
                    return;
                }
                this.input.down(first);
            } else if (this.editor.told !== null && this.input.free) {
                const view = this.view.editView();
                if (view !== null && this.editor.down(pointer, view)) {
                    return;
                }
            }
        }
        this.input.down(pointer);
    }

    move(pointer: Pointer): void {
        if (this.editor.pointer !== pointer.id) {
            this.input.move(pointer);
            return;
        }
        const { bars, end } = this.view.notes();
        this.sounding(() => this.editor.move(pointer, bars, end));
    }

    up(pointer: Pointer, cancelled: boolean): void {
        if (this.editor.pointer !== pointer.id) {
            this.input.up(pointer, cancelled);
            return;
        }
        const tapped = !cancelled && !this.editor.leads;
        const asked = this.sounding(() => this.editor.up(cancelled));
        if (tapped) {
            // Its touch reaches over the notes beside it: a tap is that of the lane under the finger.
            this.view.tap(pointer.x, pointer.y);
        }
        if (asked !== null) {
            this.view.change(asked);
        }
    }

    /** Does a step with the note held; the key it is led to sounds until it goes on or is let go. */
    sounding<T>(step: () => T): T {
        const before = this.editor.key;
        const done = step();
        const now = this.editor.key;
        if (before !== now) {
            if (before !== null) {
                this.view.key(before, false);
            }
            if (now !== null) {
                this.view.key(now, true);
            }
        }
        this.view.wake();
        return done;
    }
}
