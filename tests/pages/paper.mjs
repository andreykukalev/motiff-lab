// The empty paper of the iPad's score page takes a finger's touch wherever it shows, to the edges of the room (kit rules,
// «Скрыть панели»; E-paper-14, #1241): over and under a page shorter than the room, on the first page and on a later one of
// the row; and in «Ноты крупно» the paper round the place engraved large (E-paper-21). What a page's stylesheet leaves outside
// the body hears no touch, which only a browser can show. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** The notes' room in a third of the screen in landscape, in a half in portrait and with the whole screen in portrait. */
const ROOMS = [{ width: 375, height: 680 }, { width: 417, height: 880 }, { width: 1024, height: 1366 }];

/** Where the paper is touched, from the room's edges: beside the page, over it and under it. */
const touches = ({ width, height }) => [{ x: 4, y: height / 3 }, { x: width / 2, y: 4 }, { x: width / 2, y: height - 4 }];

/** What a touch may tell the app of the sheet; its layout and the pages in view tell of themselves meanwhile. */
const ANSWERS = ["blank", "place", "chosen", "cleared", "picked"];

/** What a touch of the room at a point told the app of the sheet. */
async function told(page, { x, y }) {
    await page.evaluate(() => (window.told.length = 0));
    await page.touchscreen.tap(x, y);
    const heard = await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => done(window.told))));
    return heard.flatMap(Object.keys).filter((kind) => ANSWERS.includes(kind)).join(", ") || "nothing";
}

/** Opens «Ноты крупно» at the fixture's place; where the note `at` in it is, the first or, as `at` counts, -1 the last. */
export async function openLarge(page, at = 0) {
    const { pages, timemap } = fixture.card;
    await page.evaluate(({ pages, timemap, lines }) => {
        window.motiff.beats({ lines });
        window.motiff.focus({ open: true });
        window.motiff.card({ pages, timemap, start: 0 });
        window.motiff.playheads({ selection: null, loop: false });
    }, { pages, timemap, lines: fixture.beats });
    return page.evaluate((at) => {
        const { x, y, width, height } = [...document.querySelectorAll("#focus g.note g.notehead")].at(at).getBoundingClientRect();
        return { x: x + width / 2, y: y + height / 2 };
    }, at);
}

/** The touches in «Ноты крупно» that told another thing than they should: the sides and the room under the bars are paper, a note is not. */
async function largeFaults(page) {
    const note = await openLarge(page);
    const { width, height } = page.viewportSize();
    const wanted = [["the side", { x: 4, y: note.y }, "blank"], ["under the bars", { x: width / 2, y: height - 4 }, "blank"], ["a note", note, "place"]];
    const faults = [];
    for (const [name, at, answer] of wanted) {
        const heard = await told(page, at);
        if (heard !== answer) {
            faults.push(`${width} × ${height}, «Ноты крупно», a touch of ${name} told: ${heard}`);
        }
    }
    return faults;
}

/** The touches that told the app nothing, or something else than `blank`; `open` opens the score's page in a page of the browser's. */
export async function paperFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        await page.evaluate(({ svg, timemap }) => {
            window.told = [];
            window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
            const kit = { select: "touch", tap: true, handles: false };
            window.motiff.show({ pages: [svg, svg], timemap });
            window.motiff.input({ touch: kit, pen: kit, places: true });
            window.motiff.mode({ name: "select" });
            window.motiff.pageView({ turning: "pages", size: "page" });
        }, { svg: fixture.pages[0], timemap: fixture.timemap });
        for (const view of [1, 2]) {
            for (const { x, y } of touches(room)) {
                const heard = await told(page, { x, y });
                if (heard !== "blank") {
                    faults.push(`${room.width} × ${room.height}, page ${view}, a touch at ${Math.round(x)}, ${Math.round(y)} told: ${heard}`);
                }
            }
            await page.evaluate(() => window.motiff.turn({ by: 1 }));
        }
        faults.push(...(await largeFaults(page)));
        await page.close();
    }
    return faults;
}
