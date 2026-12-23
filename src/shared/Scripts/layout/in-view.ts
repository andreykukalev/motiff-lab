// When something shown inside a scroller follows the sound: only when the sound comes to a part that is not wholly seen
// does the scroller move, and then that part comes to its top, so what the musician scrolled to stays as long as it can.
// Pure, so Node tests it.

/** A part of what scrolls, in its own pixels. */
export interface Part {
    top: number;
    bottom: number;
}

/** The part a scroller was last taken to: it moves again only as the sound comes to another, or after `forget`. */
export class Following {
    private top: number | null = null;

    /** Where the scroller goes for the part the sound is in now; undefined to leave it where it is. */
    to(part: Part, scrollTop: number, viewHeight: number): number | undefined {
        if (part.top === this.top) {
            return undefined;
        }
        this.top = part.top;
        return scrollToShow(part, scrollTop, viewHeight);
    }

    /** Something else is shown, or in another room: the part may be out of view though it is the same one. */
    forget(): void {
        this.top = null;
    }
}

/** Where the scroller goes so that a part is seen; undefined when it is seen already, between `scrollTop` and the view's foot. */
export function scrollToShow(part: Part, scrollTop: number, viewHeight: number): number | undefined {
    return part.top >= scrollTop && part.bottom <= scrollTop + viewHeight ? undefined : part.top;
}
