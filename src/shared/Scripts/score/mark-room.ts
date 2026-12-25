// Where a pencil's stroke may stand once its bars went to other lines (#1354): a stroke belongs to the bar it was begun in and
// never changes its shape, so in another layout it may reach past its page. It is moved back whole, the shortest way, and only
// as it is shown: what is saved of it stays, so the lines it was written on have it exactly in its place again. Pure functions;
// page-ink.ts measures the pages and draws.
import type { PagePoint } from "./page-contract.js";

/** A box in the document's pixels. */
export interface MarkRoom {
    left: number;
    right: number;
    top: number;
    bottom: number;
}

/**
 * The room of each page: to the middle of the clean paper between it and the page beside, over or under it, and to the
 * edge of the `whole` where there is none. A stroke ends at the screen's edge as it is written, so with one page on the
 * screen it is in its room where it was written.
 */
export function pageRooms(pages: readonly MarkRoom[], whole: MarkRoom): MarkRoom[] {
    return pages.map((page) => {
        const beside = pages.filter((other) => other.top < page.bottom && other.bottom > page.top);
        const inColumn = pages.filter((other) => other.left < page.right && other.right > page.left);
        const before = (edge: number, ends: number[], least: number): number => ends.length > 0 ? (edge + Math.max(...ends)) / 2 : least;
        const after = (edge: number, starts: number[], most: number): number => starts.length > 0 ? (edge + Math.min(...starts)) / 2 : most;
        return {
            left: before(page.left, beside.map((other) => other.right).filter((right) => right <= page.left), whole.left),
            right: after(page.right, beside.map((other) => other.left).filter((left) => left >= page.right), whole.right),
            top: before(page.top, inColumn.map((other) => other.bottom).filter((bottom) => bottom <= page.top), whole.top),
            bottom: after(page.bottom, inColumn.map((other) => other.top).filter((top) => top >= page.bottom), whole.bottom),
        };
    });
}

/** How far a stroke's `points`, begun in a `bar`, are moved to stand in the room of the bar's page; nowhere with no such page. */
export function movedIntoRoom(points: readonly PagePoint[], bar: MarkRoom, rooms: readonly MarkRoom[]): PagePoint {
    const middle = { x: (bar.left + bar.right) / 2, y: (bar.top + bar.bottom) / 2 };
    const room = rooms.find(({ left, right, top, bottom }) => middle.x >= left && middle.x <= right && middle.y >= top && middle.y <= bottom);
    return room === undefined ? { x: 0, y: 0 } : {
        x: along(points.map((point) => point.x), room.left, room.right),
        y: along(points.map((point) => point.y), room.top, room.bottom),
    };
}

/** The shortest way between two edges; one that is longer than the room starts at its first. */
function along(places: readonly number[], first: number, last: number): number {
    const least = Math.min(...places), most = Math.max(...places);
    return least < first || most - least > last - first ? first - least : Math.min(0, last - most);
}
