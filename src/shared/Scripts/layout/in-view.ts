// When something shown inside a scroller follows the sound: only when the sound comes to a part that is not wholly seen
// does the scroller move, and then that part comes to its top, so what the musician scrolled to stays as long as it can.
// Pure, so Node tests it.

/** A part of what scrolls, in its own pixels. */
export interface Part {
    top: number;
    bottom: number;
}

/** Where the scroller goes so that a part is seen; undefined when it is seen already, between `scrollTop` and the view's foot. */
export function scrollToShow(part: Part, scrollTop: number, viewHeight: number): number | undefined {
    return part.top >= scrollTop && part.bottom <= scrollTop + viewHeight ? undefined : part.top;
}
