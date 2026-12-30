// The sheet over the falling notes (E-large-15) is one page across the room, also in the low room of an iPad on its side, and
// «Лентой» there, two pages to a row, has a last page with none beside it in the middle (E-large-27). Run by run.mjs.
import { piece } from "./panel-beside.mjs";

/** The sheet's room in the window on an 11-inch iPad (`sheetWide`, `sheetTall`), and the notes' room on its side. */
const WINDOWS = [{ width: 1194, height: 222 }, { width: 834, height: 402 }];
const NOTES = { width: 1194, height: 662 };

const boxes = (page) => page.evaluate(() => [...document.querySelectorAll("#pages > .page")].map((each) => {
    const { left, right, top } = each.getBoundingClientRect();
    return { left, right, top, middle: (left + right) / 2, room: document.documentElement.clientWidth };
}));

/** What stands off the middle of the room, or is laid in other rows than it should be; `open` opens the score's page in a page of the browser's. */
export async function windowSheetFaults(browser, open) {
    const page = await browser.newPage({ viewport: NOTES, hasTouch: true });
    await open(page);
    const { pages, timemap } = piece();
    const faults = [];
    const shown = async (room, count, size) => {
        await page.setViewportSize(room);
        await page.evaluate(([given, view]) => { window.webkit = { messageHandlers: { score: { postMessage: () => {} } } }; window.motiff.show(given); window.motiff.pageView(view); },
            [{ pages: pages.slice(0, count), timemap }, { turning: "scroll", size, ahead: false }]);
        return boxes(page);
    };
    for (const room of WINDOWS) {
        for (const { left, right, middle, room: width } of await shown(room, 3, "width")) {
            if (Math.abs(middle - width / 2) > 1 || right - left < width * 0.9) faults.push(`the window's sheet in ${room.width}×${room.height}: a page from ${left} to ${right}`);
        }
    }
    const odd = await shown(NOTES, 3, "page");
    if (Math.abs(odd[0].top - odd[1].top) > 1 || Math.abs((odd[0].left + odd[1].right) / 2 - odd[0].room / 2) > 1) faults.push("«Лентой»: the first two pages are no pair in the middle");
    if (Math.abs(odd[2].middle - odd[2].room / 2) > 1) faults.push(`«Лентой»: the last page alone has its middle at ${odd[2].middle} of ${odd[2].room}`);
    const even = await shown(NOTES, 4, "page");
    if (Math.abs(even[2].top - even[3].top) > 1) faults.push("«Лентой»: the last two of four pages are no pair");
    await page.close();
    return faults;
}
