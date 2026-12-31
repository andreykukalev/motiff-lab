// The two ends of the piece while its pages turn: its neighbour on the stack is read at sight from its first screen, or back from
// its last (behavior.md, part 11, «Игра с листа подряд»; Swift's PolkaSightInTurn), and at its own last screen the app says what is next.
import type { PageCommands } from "../page-contract.js";
import { roomInView } from "./page-layout.js";
import { withinView } from "../page-turn.js";
import { goThere } from "./page-top.js";
import { lowestTop, showView, viewAtSize } from "./page-turning.js";

/** The first screen of the first page or the last of the last, at once, and again in another room that comes on the way; nothing in «Лентой». */
export function showEnd({ last }: Parameters<PageCommands["showEnd"]>[0]): void {
    goThere(() => {
        const page = last ? viewAtSize()?.count ?? 1 : 1;
        showView(page, last ? lowestTop(page) : 0);
    });
}

/** Whether a turn forward from here has nowhere to go, `last` being the last page in view of `count`. */
export function atEnd({ last, count }: { last: number; count: number }): boolean {
    return viewAtSize() !== null && last === count && withinView(window.scrollY, roomInView(), lowestTop(), 1).turn !== 0;
}
