// Whose a short tap on the sheet is (kit «Полка», PS-15; design/polka/behavior.ru.md 4.2.16): the notes', which put the
// cursor on the beat under it, or the empty paper's, which hides the panels round the notes and brings them back. The one
// place this is decided: the page asks it for a tap (ipad-page/page-taps.ts) and for a hold or a double tap, which choose a
// bar only on the notes (selection-place-layer.ts). It knows nothing of the panels, so it answers the same with them on the
// screen and hidden. The marks that are pressed for their own sake (a phrase's number, a bookmark, a label's sign) are
// elements 44 wide of their own and take their taps before it is asked. Pure; nothing here touches the DOM.

import type { Rect } from "./page-reader.js";
import type { ScoreGeometry } from "./score-geometry.js";
import type { EdgeHandle, PlaceBox } from "../selection/selection-places.js";

/** Whose a tap is; "neither" in a gap between two systems too narrow to be paper, where it does nothing. */
export type TapOwner = "notes" | "paper" | "neither";

/** The kit's zones, in the page's pixels. */
export interface TapZones {
    /** The least width of paper (`paper-margin`): the margin at each side of the view, and a gap between two systems. */
    paper: number;
    /** The side of the square an edge of the chosen place takes (`hit-place-edge`). */
    edge: number;
    /** How far to each side of its line the cursor takes a tap (`hit-cursor`). */
    cursor: number;
    /** The slack round a system's staves, the gap between the hands included (`hit-staff`), and round a notehead (`hit-notehead`). */
    staff: number;
    head: number;
}

/** What lies on the sheet beside the engraved notes, in the geometry's pixels. */
export interface SheetNow {
    /** The part of the sheet in view, from its left to its right. */
    view: { left: number; right: number };
    /** The chosen place's boxes, one for each system, in time order, and its edges' rings under them; none with no place. */
    place: readonly PlaceBox[];
    rings: readonly EdgeHandle[];
    /** The cursor's line down its system; null while it is not drawn. */
    cursor: { x: number; top: number; bottom: number } | null;
}

/**
 * Whose a tap at (x, y) is. What the musician works with is asked first, by the kit's seniority: an edge of the chosen
 * place, the cursor, the place whole, empty in it too, then the systems with their slack; it wins wherever its zone lies
 * over paper. What is left is paper but for a narrow gap between two systems. Along the view's sides the margin is paper
 * at any height (`paper-margin`): there the slack gives way to it, the staves and the noteheads themselves do not.
 */
export function tapOwner(geometry: ScoreGeometry, sheet: SheetNow, zones: TapZones, x: number, y: number): TapOwner {
    const held = [...edgeZones(sheet, zones.edge / 2), ...cursorZone(sheet, zones.cursor), ...sheet.place];
    if (held.some((zone) => within(zone, x, y))) {
        return "notes";
    }
    const margin = x < sheet.view.left + zones.paper || x > sheet.view.right - zones.paper;
    const onSystem = geometry.systems.some((system) => within(system, x, y, margin ? 0 : zones.staff));
    if (onSystem || geometry.notes.some((note) => within(note, x, y, margin ? 0 : zones.head))) {
        return "notes";
    }
    return !margin && gapAt(geometry, zones.staff, x, y) < zones.paper ? "neither" : "paper";
}

/** The zones of the place's two edges: `reach` round each edge's line, from its top down to its ring. */
function edgeZones({ place, rings }: SheetNow, reach: number): Rect[] {
    if (place.length === 0) {
        return [];
    }
    const last = place.length - 1;
    const zone = (x: number, box: PlaceBox, ring: EdgeHandle | undefined): Rect =>
        ({ left: x - reach, right: x + reach, top: box.top - reach, bottom: Math.max(box.bottom, ring?.y ?? 0) + reach });
    return [zone(place[0].left, place[0], rings[0]), zone(place[last].right, place[last], rings[1])];
}

function cursorZone({ cursor }: SheetNow, reach: number): Rect[] {
    return cursor === null ? [] : [{ left: cursor.x - reach, right: cursor.x + reach, top: cursor.top, bottom: cursor.bottom }];
}

/**
 * How high the paper is at a point off the systems: from the slack of the system over it to that of the one under it,
 * among those that lie over or under this point. Over the first, under the last and beside them all it has no end.
 */
function gapAt(geometry: ScoreGeometry, slack: number, x: number, y: number): number {
    const across = geometry.systems.filter((system) => x >= system.left - slack && x <= system.right + slack);
    const over = Math.max(...across.filter((system) => system.bottom < y).map((system) => system.bottom + slack));
    const under = Math.min(...across.filter((system) => system.top > y).map((system) => system.top - slack));
    return under - over;
}

function within(box: Rect, x: number, y: number, slack = 0): boolean {
    return x >= box.left - slack && x <= box.right + slack && y >= box.top - slack && y <= box.bottom + slack;
}
