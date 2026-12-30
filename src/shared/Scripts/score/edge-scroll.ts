// The page scrolls by itself while something is led near the top or the bottom of what it shows: an edge of the place, a
// passage drawn (selection-place-layer.ts), a label's word (ipad-page/page-label-carry.ts).
import { scrollStep } from "../selection/selection-places.js";

/** What scrolls the page a step a frame while the pointer is there, and has moved toward that edge. */
export class EdgeScroll {
    private frame = 0;

    /** @param led where the pointer is in the window and where it was pressed, down the page; null while it leads nothing. */
    constructor(
        private readonly led: () => { y: number; from: number } | null,
        private readonly view: () => { top: number; bottom: number },
    ) {}

    /** The pointer moved: scrolls until it leaves the edge. */
    follow(): void {
        if (this.frame !== 0) {
            return;
        }
        const step = (): void => {
            const [led, view] = [this.led(), this.view()];
            const by = led === null ? 0 : scrollStep(led.y, view.top, view.bottom, undefined, undefined, led.from);
            if (by === 0) {
                this.frame = 0;
                return;
            }
            window.scrollBy(0, by);
            this.frame = window.requestAnimationFrame(step);
        };
        this.frame = window.requestAnimationFrame(step);
    }

    stop(): void {
        window.cancelAnimationFrame(this.frame);
        this.frame = 0;
    }
}
