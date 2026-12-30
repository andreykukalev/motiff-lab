// «Вид страницы» changes the view of the notes (page-turning.ts `pageView`; behavior.md, part 10, «Движение»): the line worked on
// stands where it stood on the screen. The pages at another size go to it whole; pages that turn and «Лентой», with no way
// between them, show one through the other (E-motion-5).
import { roomInView } from "./page-layout.js";
import { keptLine, standLine, stoodAt } from "./page-kept-line.js";
import { isMoving, moveFrom } from "./page-motion.js";
import { dissolve } from "./page-travel.js";

/** `show` lays the pages out in the other view, from `page` where no line worked on is in sight; `turning`: they turn now, or do no more. */
export function changeView(show: () => void, page: number, turning: boolean): void {
    const line = keptLine(window.scrollY, roomInView());
    const from = stoodAt(line?.page ?? page, window.scrollX, window.scrollY);
    const change = (): void => {
        show();
        if (line !== null) {
            standLine(line, false);
        }
    };
    if (turning || isMoving()) {
        dissolve(change);
        return;
    }
    change();
    if (from !== null) {
        moveFrom(from);
    }
}
