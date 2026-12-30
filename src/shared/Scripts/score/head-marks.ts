// The marks that stand at noteheads over the engraved score (2.0 stage 3; instruction of 29 Dec, part 8, canvas IN-28 to IN-30,
// B-93): the musician's own fingers, a fingering suggestion's digits and the names of the notes. They are a layer over the
// notes, never part of the engraving, so they move no note and cover no notehead. Each stands over or under the middle of
// its notehead, over the upper staff and under the lower, just clear of the bar's notes, stems and beams, so a bar's marks are one
// line; the marks of the notes struck together are stacked outward in the order of the notes, a name beyond the digits.
// Pure: where each mark stands from the score's geometry (score-geometry.ts), and which notehead a touch beside one means.
import type { Rect } from "./page-reader.js";

/** Whose mark it is: the musician's own finger, the app's suggested finger, or the name of the note. */
export type HeadMarkKind = "own" | "suggested" | "name";

/** A mark to draw at the note `id`. */
export interface HeadMark {
    id: string;
    /** A name's sign is its last character, ♯ or ♭: it hangs right of the name, whose own middle is over the note. */
    text: string;
    kind: HeadMarkKind;
}

/**
 * An engraved notehead as the score's geometry has it (ScoreNote): its box, the index of its bar, its staff's number and
 * the y of its stem's far end.
 */
export interface Head extends Rect {
    id: string;
    bar: number;
    staff: number;
    cx: number;
    stemEnd?: number;
}

/** A bar's staves as the score's geometry has them (ScoreBar). */
export interface HeadBar {
    staves: readonly { n: number; top: number; bottom: number }[];
}

/** A mark where it stands: `x` its middle, `y` the line it stands over or under, `row` how many marks of its group lie between. */
export interface PlacedHeadMark extends HeadMark {
    x: number;
    y: number;
    at: "above" | "below";
    row: number;
}

/**
 * Where each of `marks` stands among the engraved `heads` of the `bars`; a mark whose note is not engraved now is left
 * out. It stands over its staff, or under it on the last staff of several (the left hand's), `clear` of the staff's lines and of
 * every notehead, stem and beam of its bar on that staff. The marks of the notes struck together (`onsetOf`) stack outward over
 * the note nearest them: the digits, whoever's, in the order of the notes (over the staff the top note's digit is the highest,
 * under it the bottom note's the lowest), then the names.
 */
export function placeHeadMarks(
    marks: readonly HeadMark[],
    heads: readonly Head[],
    bars: readonly HeadBar[],
    onsetOf: (id: string) => number | undefined,
    clear: number,
): PlacedHeadMark[] {
    if (marks.length === 0) {
        return [];
    }
    const byId = new Map(heads.map((head) => [head.id, head]));
    const reach = reachOf(heads);
    const groups = new Map<string, { mark: HeadMark; head: Head }[]>();
    for (const mark of marks) {
        const head = byId.get(mark.id);
        if (head !== undefined) {
            const key = `${head.bar} ${head.staff} ${onsetOf(head.id) ?? head.id}`;
            groups.set(key, [...(groups.get(key) ?? []), { mark, head }]);
        }
    }
    return [...groups.values()].flatMap((group) => {
        const first = group[0].head;
        const staves = bars[first.bar]?.staves ?? [];
        const staff = staves.find((one) => one.n === first.staff);
        const notes = reach.get(`${first.bar} ${first.staff}`);
        if (staff === undefined || notes === undefined) {
            return [];
        }
        const below = staves.length > 1 && staves.every((one) => one.n <= staff.n);
        const y = below ? Math.max(staff.bottom, notes.bottom) + clear : Math.min(staff.top, notes.top) - clear;
        // Nearest the staff first: under it from the top note down, over it from the bottom note up; a name after the digits.
        const outward = (head: Head): number => (below ? head.top : -head.top);
        const ordered = group.sort((a, b) => Number(a.mark.kind === "name") - Number(b.mark.kind === "name") || outward(a.head) - outward(b.head));
        return ordered.map(({ mark }, row): PlacedHeadMark => ({ ...mark, x: ordered[0].head.cx, y, at: below ? "below" : "above", row }));
    });
}

/** What the noteheads of each bar's staff reach, above and below, with their stems, where the beams are. */
function reachOf(heads: readonly Head[]): Map<string, { top: number; bottom: number }> {
    const reach = new Map<string, { top: number; bottom: number }>();
    for (const head of heads) {
        const key = `${head.bar} ${head.staff}`;
        const had = reach.get(key) ?? { top: Infinity, bottom: -Infinity };
        reach.set(key, {
            top: Math.min(had.top, head.top, head.stemEnd ?? head.top),
            bottom: Math.max(had.bottom, head.bottom, head.stemEnd ?? head.bottom),
        });
    }
    return reach;
}

/**
 * The note a touch at (`x`, `y`) means by the boxes of its notehead and its digit: the one it lies on, else the nearest whose
 * middle is within `reach` (half a touch target: a notehead is far smaller than a fingertip); null when none is.
 */
export function nearestHead(x: number, y: number, heads: readonly (Rect & { id: string })[], reach: number): string | null {
    let best: string | null = null;
    let least = Infinity;
    for (const box of heads) {
        const inside = x >= box.left && x <= box.right && y >= box.top && y <= box.bottom;
        const away = inside ? 0 : Math.hypot(x - (box.left + box.right) / 2, y - (box.top + box.bottom) / 2);
        if (away <= reach && away < least) {
            best = box.id;
            least = away;
        }
    }
    return best;
}
