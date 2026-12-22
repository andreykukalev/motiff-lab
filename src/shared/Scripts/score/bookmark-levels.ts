// The levels the brackets of overlapping bookmarks stack on (ipad-page/page-bookmarks.ts). Pure.

/**
 * The levels of overlapping bookmarks, from 0 under the others: each takes the lowest level free where it starts. The web
 * app's score view and the iPad's score page stack the bookmarks' brackets by them.
 */
export function bookmarkLevels(bookmarks: readonly { start: number; end: number }[]): number[] {
    const order = bookmarks.map((bookmark, index) => ({ ...bookmark, index })).sort((a, b) => a.start - b.start || b.end - a.end);
    const ends: number[] = [];
    const levels = new Array<number>(bookmarks.length).fill(0);
    for (const bookmark of order) {
        let level = ends.findIndex((end) => end <= bookmark.start);
        if (level < 0) {
            level = ends.length;
            ends.push(0);
        }
        ends[level] = bookmark.end;
        levels[bookmark.index] = level;
    }
    return levels;
}
