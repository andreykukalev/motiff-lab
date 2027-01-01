// The touches the place rule's layer (selection-place-layer.ts) keeps from WebKit's own scrolling, zoom and click, while
// the rule is on: the stylus' where it selects at once (v0.6.3, #608: it never moves the page then; under the kit's `touch` rule its touches are a finger's), on what is pressed for its own sake
// too (a label's sign; #1330), but never where it writes: WebKit lets no gesture over the web view take a touch
// the page kept from its start, the pen's own (InkInput) among them (#1381); and a finger's on an edge of the place under the kit's `touch` rule,
// which moves at once, so WebKit must not start to scroll the page from it (its first move would cancel the pointer before
// the edge is taken). A finger's other touches stay the page's. A touch kept from its start brings no click, so the layer
// asks as the pointer lifts (`liftedClickless`) and hands a tap to the page itself (E-pagecursor-7); the stylus' tap on what
// is pressed for its own sake is told from here (`pressed`), by the touch alone, as such an element may keep its pointer's
// events to itself (`#ahead`).

import { tapSlop } from "./short-press.js";

/** What the layer reads of a press as it comes down and lifts. */
export type PlacePress = Pick<PointerEvent, "pointerId" | "pointerType" | "isPrimary" | "button" | "clientX" | "clientY" | "timeStamp" | "target">;

/** What the touches ask of the layer. */
export interface TouchHost {
    /** Whether the rule takes the presses now. */
    on(): boolean;
    /** Whether the rule takes the stylus' presses now: not where the stylus writes. */
    takesStylus(): boolean;
    /** Whether the stylus goes as a finger now, by the kit's `touch` rule. */
    stylusAsFinger(): boolean;
    /** Whether what is touched is pressed for its own sake. */
    own(target: EventTarget | null): boolean;
    /** Whether a finger at this point of the window lands on an edge that it moves at once. */
    onEdge(clientX: number, clientY: number): boolean;
    /** The stylus tapped what is pressed for its own sake, and no click follows. */
    pressed(touch: Touch): void;
    /** Whether a finger's gesture moves the selection now: then it does not move the page. */
    fingerHolds(): boolean;
}

export class PlaceTouches {
    /**
     * Whether the stylus' touch, and a lone finger's, was kept from its start. Apart, as a hand rests beside the stylus: it
     * takes nothing from the stylus' tap, and nothing of the stylus' is a finger's.
     */
    private readonly clickless = { stylus: false, finger: false };
    /** The stylus' touch now on what is pressed for its own sake, as it came down. */
    private onSign: { id: number; x: number; y: number } | null = null;

    constructor(
        private readonly root: HTMLElement,
        private readonly host: TouchHost,
    ) {
        root.addEventListener("touchstart", this.onStart, { passive: false });
        root.addEventListener("touchmove", this.onMove, { passive: false });
        root.addEventListener("touchend", this.onEnd, { passive: true });
        root.addEventListener("touchcancel", this.onEnd, { passive: true });
    }

    dispose(): void {
        this.root.removeEventListener("touchstart", this.onStart);
        this.root.removeEventListener("touchmove", this.onMove);
        this.root.removeEventListener("touchend", this.onEnd);
        this.root.removeEventListener("touchcancel", this.onEnd);
    }

    /** Whether the touch of this pointer, lifted now, was kept from its start, so that no click follows; asked once, it forgets it. */
    liftedClickless(pointerType: string): boolean {
        const kind = pointerType === "pen" ? "stylus" : "finger";
        const clickless = this.clickless[kind];
        this.clickless[kind] = false;
        return clickless;
    }

    private readonly onStart = (event: TouchEvent): void => {
        const stylus = stylusTouch(event);
        const taken = stylus !== undefined && !this.host.stylusAsFinger() ? this.host.takesStylus() : this.host.on() && this.edgeTouch(stylus ?? event.changedTouches[0]) && !this.host.own(event.target);
        const kept = event.cancelable && taken;
        if (kept) {
            event.preventDefault();
        }
        if (stylus !== undefined) {
            this.clickless.stylus = kept;
            this.onSign = kept && this.host.own(stylus.target) ? { id: stylus.identifier, x: stylus.clientX, y: stylus.clientY } : null;
        }
        // Two fingers are no tap, wherever each lands.
        this.clickless.finger = kept && stylus === undefined && event.touches.length <= 1;
    };

    /** The stylus lifted, or its touch taken by the system: near where it came down on a sign it pressed the sign. */
    private readonly onEnd = (event: TouchEvent): void => {
        const from = this.onSign;
        const lifted = [...event.changedTouches].find((touch) => touch.identifier === from?.id);
        if (from === null || lifted === undefined) {
            return;
        }
        this.onSign = null;
        if (event.type === "touchend" && Math.hypot(lifted.clientX - from.x, lifted.clientY - from.y) < tapSlop()) {
            this.host.pressed(lifted);
        }
    };

    private edgeTouch(touch: Touch | undefined): boolean {
        return touch !== undefined && this.host.onEdge(touch.clientX, touch.clientY);
    }

    private readonly onMove = (event: TouchEvent): void => {
        if (event.cancelable && (this.host.fingerHolds() || (this.host.takesStylus() && !this.host.stylusAsFinger() && stylusTouch(event) !== undefined))) {
            event.preventDefault();
        }
    };
}

/** The stylus' touch of a touch event, a hand's beside it left out (WebKit names the Apple Pencil's touches "stylus"). */
function stylusTouch(event: TouchEvent): Touch | undefined {
    return [...event.changedTouches].find((touch) => (touch as Touch & { touchType?: string }).touchType === "stylus");
}
