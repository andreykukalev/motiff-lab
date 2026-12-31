// Where two places of a piece stand one under the other (kit «Полка», «Сравнение»; canvas F-07, F-19…F-24): how large their
// notes are, which runs of the same bars are folded into a tile where all does not fit, where each bar goes, and where the words
// of the differences stand between the rows. Free of the DOM, so Node tests it (tests/shared/compare-layout.test.mjs).

/** A pair of bars' edges in the engraving, in its own pixels. */
export interface Column {
    left: number;
    right: number;
}

/** A run of the same bars that may be folded: its first and last pair, from 0, and the room its clef and key take again after it, in the engraving's pixels. */
export interface FoldRun {
    from: number;
    to: number;
    opening: number;
}

/** The room the notes have, a tile's width and the gap round it, in the screen's pixels; the least and the largest scale of the notes. */
export interface Limits {
    room: number;
    tile: number;
    gap: number;
    least: number;
    most: number;
}

export interface Layout {
    scale: number;
    /** Where each pair of bars begins on the screen; null while it is folded. */
    bars: (number | null)[];
    /** Where the tile of each run stands; null while it is not folded. */
    tiles: (number | null)[];
    width: number;
}

/** The places laid out: whole where they fit, else with every run folded but those `opened` (by index). */
export function layOut(columns: Column[], folds: FoldRun[], opened: ReadonlySet<number>, limits: Limits): Layout {
    const { room, tile, gap, least, most } = limits;
    const whole = columns.at(-1)!.right;
    const folded = whole * least <= room ? [] : folds.filter((_, index) => !opened.has(index));
    const starts = folded[0]?.from === 0 ? 0 : columns[0]!.left;
    const inFold = (bar: number): FoldRun | undefined => folded.find((fold) => bar >= fold.from && bar <= fold.to);
    const shown = columns.reduce((sum, column, bar) => sum + (inFold(bar) ? 0 : column.right - column.left), starts)
        + folded.reduce((sum, fold) => sum + (fold.to < columns.length - 1 ? fold.opening : 0), 0);
    const scale = Math.min(most, Math.max(least, (room - folded.length * (tile + 2 * gap)) / shown));
    let x = starts * scale;
    const layout: Layout = { scale, bars: [], tiles: folds.map(() => null), width: 0 };
    columns.forEach((column, bar) => {
        const fold = inFold(bar);
        if (fold === undefined) {
            layout.bars.push(x);
            x += (column.right - column.left) * scale;
            return;
        }
        layout.bars.push(null);
        if (bar !== fold.from) return;
        x += bar === 0 ? 0 : gap;
        layout.tiles[folds.indexOf(fold)] = x;
        x += tile + (fold.to < columns.length - 1 ? gap + fold.opening * scale : 0);
    });
    layout.width = x;
    return layout;
}

/** The words of a difference: the middle of its frame and how wide they are. */
export interface Words {
    middle: number;
    width: number;
}

/**
 * Where the words of the differences stand in the band between the rows, `width` wide: each at the middle of its frame, on the lowest level
 * where it covers neither the words before it nor the second row's head, which ends at `head` on the lowest.
 */
export function stacked(words: Words[], head: number, width: number, gap: number): { left: number; level: number }[] {
    const ends = [head];
    return words.map((each) => {
        const left = Math.max(0, Math.min(each.middle - each.width / 2, width - each.width));
        const free = ends.findIndex((end) => end + gap <= left);
        const level = free < 0 ? ends.length : free;
        ends[level] = left + each.width;
        return { left, level };
    });
}
