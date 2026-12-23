// The touches the place rule's layer (selection-place-layer.ts) keeps from WebKit's own scrolling, zoom and click, while
// the rule is on: the stylus' (v0.6.3, #608: it selects and never moves the page), but on what is pressed for its own sake
// (a bookmark, a margin note), which a tap opens; and a finger's on an edge of the place under the kit's `touch` rule,
// which moves at once, so WebKit must not start to scroll the page from it (its first move would cancel the pointer before
// the edge is taken). A finger's other touches stay the page's. A touch kept from its start brings no click, so the layer
// asks as the pointer lifts (`liftedClickless`) and hands a tap to the page itself (E-pagecursor-7).

/** What the touches ask of the layer. */
export interface TouchHost {
    /** Whether the rule takes the presses now. */
    on(): boolean;
    /** Whether what is touched is pressed for its own sake. */
    own(target: EventTarget | null): boolean;
    /** Whether a finger at this point of the window lands on an edge that it moves at once. */
    onEdge(clientX: number, clientY: number): boolean;
    /** Whether a finger's gesture moves the selection now: then it does not move the page. */
    fingerHolds(): boolean;
}

export class PlaceTouches {
    /** Whether the touch down now was kept from its start, and whether it is the stylus'. */
    private clickless = false;
    private stylus = false;

    constructor(
        private readonly root: HTMLElement,
        private readonly host: TouchHost,
    ) {
        root.addEventListener("touchstart", this.onStart, { passive: false });
        root.addEventListener("touchmove", this.onMove, { passive: false });
    }

    dispose(): void {
        this.root.removeEventListener("touchstart", this.onStart);
        this.root.removeEventListener("touchmove", this.onMove);
    }

    /** Whether the touch lifted now was kept from its start, so that no click follows; asked once, it forgets it. */
    liftedClickless(): boolean {
        const clickless = this.clickless;
        this.clickless = false;
        return clickless;
    }

    private readonly onStart = (event: TouchEvent): void => {
        const kept = event.cancelable && this.host.on() && (stylusTouch(event) || this.edgeTouch(event)) && !this.host.own(event.target);
        if (kept) {
            event.preventDefault();
        }
        if (event.touches.length <= 1) {
            this.clickless = kept;
            this.stylus = stylusTouch(event);
        } else if (!this.stylus) {
            // Two fingers are no tap, wherever each lands; a hand that comes down beside the stylus takes nothing from its tap.
            this.clickless = false;
        }
    };

    private edgeTouch(event: TouchEvent): boolean {
        const touch = event.changedTouches[0];
        return touch !== undefined && this.host.onEdge(touch.clientX, touch.clientY);
    }

    private readonly onMove = (event: TouchEvent): void => {
        if (event.cancelable && (this.host.fingerHolds() || (this.host.on() && stylusTouch(event)))) {
            event.preventDefault();
        }
    };
}

/** Whether a touch event moves the stylus (WebKit names the Apple Pencil's touches "stylus"). */
function stylusTouch(event: TouchEvent): boolean {
    return [...event.changedTouches].some((touch) => (touch as Touch & { touchType?: string }).touchType === "stylus");
}
