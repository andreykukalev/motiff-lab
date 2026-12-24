// Room among the engraved systems for what of a PDF was not read (kit rules, «PDF: все состояния», «Ноты из PDF»; canvas
// PD-18): where it goes, and the page as it is once the systems after it stand lower. DOM-free, so tests/shared reads it;
// ipad-page/page-unread.ts moves the engraved systems by it. Nothing is engraved again.
import type { PageGeometry, Rect } from "./page-reader.js";

/** A place between systems: the page by its index, and the system of it that the room comes before, their count for after the last. */
export interface RoomPlace {
    page: number;
    before: number;
}

/** Room `height` high at a page's place, in page units. */
export interface Room {
    before: number;
    height: number;
}

/**
 * Where the bars missing before the bar that starts at `tick` would stand (`after`: after the last bar): before the bar's
 * system, at the foot of the page before where it opens a page. A bar inside a system has its missing bars after that
 * system, whose engraving is not cut. None for a tick no bar starts at.
 */
export function roomPlace(pages: readonly PageGeometry[], onsetOf: (id: string) => number | undefined, tick: number, after: boolean): RoomPlace | null {
    const footOf = (upTo: number): RoomPlace | null => {
        for (let page = upTo - 1; page >= 0; page -= 1) {
            if (pages[page].systems.length > 0) {
                return { page, before: pages[page].systems.length };
            }
        }
        return null;
    };
    if (after) {
        return footOf(pages.length);
    }
    for (const [page, { bars, systems }] of pages.entries()) {
        const index = bars.findIndex((bar) => onsetOf(bar.id) === tick);
        if (index >= 0) {
            const { system } = bars[index];
            if (systems[system].bars[0] !== index) {
                return { page, before: system + 1 };
            }
            return system > 0 ? { page, before: system } : footOf(page) ?? { page, before: 0 };
        }
    }
    return null;
}

/** How far down each system of a page stands with its `rooms`. */
export function shifts(page: PageGeometry, rooms: readonly Room[]): number[] {
    return page.systems.map((_, system) => rooms.reduce((sum, room) => (room.before <= system ? sum + room.height : sum), 0));
}

function lowered<Box extends Rect>(box: Box, by: number): Box {
    return { ...box, top: box.top + by, bottom: box.bottom + by };
}

/** The page `height` high with each of its systems lower by its `shift`, with all that is read of them. */
export function withRooms(page: PageGeometry, shift: readonly number[], height: number): PageGeometry {
    const by = (bar: number): number => shift[page.bars[bar].system];
    return {
        ...page,
        height,
        systems: page.systems.map((system, index) => lowered(system, shift[index])),
        bars: page.bars.map((bar, index) => ({
            ...lowered(bar, by(index)), staves: bar.staves.map((staff) => lowered(staff, by(index))), ink: lowered(bar.ink, by(index)),
        })),
        notes: page.notes.map((note) => ({
            ...lowered(note, by(note.bar)), cy: note.cy + by(note.bar), ...(note.stemEnd === undefined ? {} : { stemEnd: note.stemEnd + by(note.bar) }),
        })),
    };
}
