// The sound's cursor while the lines go to other places (page-lines-motion.ts): over the pictures of the notes, with its bar, by
// the sound, which does not wait for them: from where it stands for the moment heard on the lines before to where it does on
// the page, by the same share of the way as the bar. The page's own cursor (page-playheads.ts) goes on under the pictures.
import type { Playhead } from "../score-geometry.js";
import { cursorTick, playheadAt } from "./page-playheads.js";
import { state } from "./page-state.js";

/** Where the cursor is, on the screen. */
export type CursorPlace = Pick<Playhead, "x" | "top" | "bottom">;

/** The cursor over the pictures, and where it stands for a tick on the lines before. */
export interface SeenCursor {
    element: HTMLElement;
    at: (tick: number) => CursorPlace | null;
}

function onScreen(place: Playhead | undefined, x: number, y: number): CursorPlace | null {
    return place === undefined ? null : { x: place.x - x, top: place.top - y, bottom: place.bottom - y };
}

/** The cursor as it is drawn now, to be led over the pictures; `seen`: where it is seen, on its way. None while it does not show. */
export function cursorBefore(seen: CursorPlace | null): SeenCursor | null {
    const shown = document.querySelector<HTMLElement>("body > .ph-black");
    if (shown === null || shown.hidden) {
        return null;
    }
    const element = shown.cloneNode(true) as HTMLElement;
    const { geometry, timeline } = state;
    const [x, y] = [window.scrollX, window.scrollY];
    const at = (tick: number): CursorPlace | null => onScreen(timeline === null ? undefined : geometry?.playhead(tick, (id) => timeline.onsetOf(id)), x, y);
    const stands = at(cursorTick());
    const by = seen === null || stands === null ? { x: 0, top: 0, bottom: 0 } : { x: seen.x - stands.x, top: seen.top - stands.top, bottom: seen.bottom - stands.bottom };
    return {
        element,
        at: (tick) => {
            const place = at(tick);
            return place === null ? null : { x: place.x + by.x, top: place.top + by.top, bottom: place.bottom + by.bottom };
        },
    };
}

/** Where the cursor is over the pictures now: `share` of the way from its old line to its place on the page. */
export function cursorOn(cursor: SeenCursor, share: number | null): CursorPlace | null {
    const was = cursor.at(cursorTick());
    const now = share === null ? null : onScreen(playheadAt(cursorTick()), window.scrollX, window.scrollY);
    if (was === null || now === null || share === null) {
        return was;
    }
    const at = (from: number, to: number): number => from + (to - from) * share;
    return { x: at(was.x, now.x), top: at(was.top, now.top), bottom: at(was.bottom, now.bottom) };
}

/** Draws the cursor over the pictures each frame, so the sound is not left waiting; `share` null: on the lines before. */
export function leadCursor(cursor: SeenCursor | null, share: () => number | null): { frame: number } {
    const drawing = { frame: 0 };
    const draw = (): void => {
        const place = cursor === null ? null : cursorOn(cursor, share());
        if (cursor !== null && place !== null) {
            Object.assign(cursor.element.style, { transform: `translate(${place.x - 1}px, ${place.top}px)`, height: `${place.bottom - place.top}px` });
        }
        drawing.frame = cursor === null ? 0 : requestAnimationFrame(draw);
    };
    draw();
    return drawing;
}
