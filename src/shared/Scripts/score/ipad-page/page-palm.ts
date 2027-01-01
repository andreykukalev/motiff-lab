// The palm beside the stylus (canvas ST-01; design/polka/behavior.ru.md, 4.11.9): what the hand began on the sheet before the
// stylus came is let go, as the system lets a touch go, and while the stylus is on the screen and the kit's `stylus-palm` after
// it no touch of the hand reaches the page: it chooses, taps and scrolls nothing. The stylus's own the page hears only while it does not write.
import type { PageCommands } from "../page-contract.js";
import { token } from "../../layout/tokens.js";

/**
 * The hand's touches on the sheet by id, each with the element that hears it, and those not heard; until when a new one is
 * not, and until when a click is still of a touch that was not.
 */
const hand = { down: new Map<number, EventTarget>(), unheard: new Set<number>(), quietUntil: -Infinity, clickUntil: -Infinity };

/** Listens before every other listener of the page, so a touch not heard reaches none of them. */
export function listenPalm(): void {
    const hears = (name: string, heard: (event: PointerEvent) => boolean): void => {
        window.addEventListener(name, (event) => {
            if (!heard(event as PointerEvent)) {
                event.stopImmediatePropagation();
            }
        }, { capture: true, passive: true });
    };
    for (const name of ["pointerdown", "gotpointercapture", "pointermove"]) {
        hears(name, (event) => event.pointerType !== "touch" || touches(event));
    }
    for (const name of ["pointerup", "pointercancel"]) {
        hears(name, (event) => event.pointerType !== "touch" || lifts(event));
    }
    hears("click", () => performance.now() >= hand.clickUntil);
    hears("touchmove", () => performance.now() >= hand.quietUntil);
}

/** The stylus came to the sheet (`on`) or left it: lets go of the hand's touches, and hears the hand again only after the kit's time. */
export function quietHand(on: Parameters<PageCommands["writing"]>[0]["on"]): void {
    hand.quietUntil = on ? Infinity : performance.now() + palmTime();
    if (!on) {
        return;
    }
    for (const [pointerId, target] of [...hand.down]) {
        target.dispatchEvent(new PointerEvent("pointercancel", { pointerId, pointerType: "touch", bubbles: true }));
        hand.unheard.add(pointerId);
    }
}

/** A touch of the hand came down or moved: whether the page hears it. Follows the hand's touches. */
function touches({ type, pointerId, target }: PointerEvent): boolean {
    if (type === "pointerdown") {
        hand.unheard.delete(pointerId);
        if (performance.now() < hand.quietUntil) {
            hand.unheard.add(pointerId);
        }
    }
    const heard = !hand.unheard.has(pointerId);
    if (heard && target !== null) {
        hand.down.set(pointerId, target);
    }
    return heard;
}

/** A touch of the hand lifted or was let go: whether the page hears it, and the click that follows it. Follows the hand's touches. */
function lifts({ pointerId }: PointerEvent): boolean {
    const heard = !hand.unheard.delete(pointerId);
    hand.down.delete(pointerId);
    hand.clickUntil = heard ? -Infinity : performance.now() + palmTime();
    return heard;
}

function palmTime(): number {
    return Number.parseFloat(token("polka-measure-stylus-palm")) || 0;
}
