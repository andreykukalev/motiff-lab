// «Только целые строки» (kit rules of «Полка», «Скрыть панели»; canvas BP-11): with the panels away the system the view's foot
// cuts gives its place to clean paper. Where that paper begins and how far a turn goes then, kept free of the DOM, so Node tests the rule
// (tests/shared/cut-line.test.mjs); the iPad's page lays it (ipad-page/page-cut-line.ts).

/** A system as the rule needs it, in the document's pixels: from the top of what belongs to it to its lowest ink. */
export interface FootLine {
    top: number;
    bottom: number;
}

/** The view's top and foot, in the document's pixels. */
export interface LineView {
    top: number;
    foot: number;
}

/** A system the view's foot cuts: where the paper over it begins, and where the next view starts to show it whole. */
export interface CutLine {
    from: number;
    next: number;
}

/**
 * The system of `lines` (one page's column, top to bottom) that the view's foot cuts; null where it cuts none, or where no
 * system is whole in view: the notes never give way to paper alone. A line may reach past the foot by `slack`, the room
 * kept under its ink. The paper never covers ink of the whole line above it.
 */
export function cutLine(lines: readonly FootLine[], view: LineView, slack: number): CutLine | null {
    const whole = lines.filter((line) => line.top >= view.top - 1 && line.bottom - slack <= view.foot);
    const cut = lines.find((line) => line.top < view.foot && line.bottom - slack > view.foot);
    const above = whole[whole.length - 1];
    if (cut === undefined || above === undefined) {
        return null;
    }
    const ink = above.bottom - slack;
    return { from: Math.max(cut.top, ink), next: Math.min(cut.top, ink) };
}

/**
 * Where the view a turn back from `view` begins: its own height higher, or less far, where the system its top cuts then
 * stands whole at the foot, from its own top when it is taller than the view. Else its upper part, under the paper at that
 * foot, would be in no view on the way back.
 */
export function backTop(lines: readonly FootLine[], view: LineView, slack: number): number {
    const room = view.foot - view.top;
    const cut = lines.find((line) => line.top < view.top - 1 && line.bottom - slack > view.top);
    if (cut === undefined) {
        return view.top - room;
    }
    // Whole pixels, so that no part of one leaves the system cut again.
    const atFoot = Math.ceil(cut.bottom - slack - room);
    return Math.max(view.top - room, atFoot <= cut.top + 1 ? atFoot : Math.floor(cut.top));
}
