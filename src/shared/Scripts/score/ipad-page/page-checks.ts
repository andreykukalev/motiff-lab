// What a PDF's reading left in doubt, as Swift sends it (canvas PD-18): the bars that may be wrong (page-doubts.ts) and the
// pages not read (page-unread.ts), whose room among the systems is made by a layout.
import type { PageCommands } from "../page-contract.js";
import { setDoubts } from "./page-doubts.js";
import { layout } from "./page-layout.js";
import { keepTop } from "./page-top.js";
import { setUnread } from "./page-unread.js";

let unread = "[]";

/**
 * The bars read with doubts and the pages not read; none of either draws none. Pages not read that change are given their
 * room, the notes in view kept where they are. Answers how many bars are framed.
 */
export function checks({ doubtful = [], unread: pages = [] }: Parameters<PageCommands["checks"]>[0]): number {
    const places = JSON.stringify(pages);
    if (places !== unread) {
        unread = places;
        setUnread(pages);
        const bringBack = keepTop(true);
        layout();
        bringBack();
    }
    return setDoubts(doubtful);
}
