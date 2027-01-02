// The sheet of notes over «Падающие ноты» (behavior.md, 4.4.9): two lines of those on the screen, as large as their room lets
// them be, a little smaller than the room is wide or as wide as it. Which line is the upper one and how large the sheet is in
// what room, kept free of the DOM; ipad-page/page-fall-sheet.ts measures the lines and lays the sheet out by it.

/** Heights as shares of the sheet's width, so they hold for any: of the highest line, of one with the edge of the next under it, of the two shown, and of the highest two. */
export interface FallLines {
    line: number;
    edge: number;
    two: number;
    highest: number;
}

/** In a room `room` high the sheet is `share` of its width; both are shares of the room's width. */
export interface FallStop {
    room: number;
    share: number;
}

/** A line of the notes down the document. */
export interface FallLine {
    top: number;
    bottom: number;
}

/**
 * How large the sheet is in lower and higher rooms, straight from one stop to the next: one line fills the whole width, two are
 * as large as they fit, and between the two the sheet is the smallest it may be (`least`) until only an edge of the second is left.
 */
export function fallStops({ line, edge, two }: FallLines, least: number): FallStop[] {
    const small = two * least;
    const first = edge * least;
    return [
        ...(line < Math.min(first, small) ? [{ room: line, share: 1 }] : []),
        ...(first < small ? [{ room: first, share: least }] : []),
        { room: small, share: least }, { room: two, share: 1 },
    ];
}

/** The sheet's share of the width in a room `room` high, by its stops; past the ends as at them. */
export function shareIn(room: number, stops: readonly FallStop[]): number {
    const next = stops.findIndex((stop) => stop.room >= room);
    if (next <= 0) {
        return stops[next < 0 ? stops.length - 1 : 0].share;
    }
    const [low, high] = [stops[next - 1], stops[next]];
    return low.share + (high.share - low.share) * (room - low.room) / (high.room - low.room);
}

/**
 * The upper of the two lines shown: the cursor's where it is whole between `top` and `bottom`, else the first that is, else the
 * one nearest the middle; of the last line the one before it, as there are always two. `lines` are those of the view, `cursor` the index
 * of the cursor's among them. Lines may miss by `slack`.
 */
export function upperLine(lines: readonly FallLine[], cursor: number, top: number, bottom: number, slack: number): number {
    const whole = (line: FallLine | undefined): boolean => line !== undefined && line.top >= top - slack && line.bottom <= bottom + slack;
    if (whole(lines[cursor])) {
        return cursor;
    }
    const first = lines.findIndex(whole);
    if (first >= 0) {
        return first;
    }
    const off = lines.map((line) => Math.abs((line.top + line.bottom) / 2 - (top + bottom) / 2));
    return off.indexOf(Math.min(...off));
}
