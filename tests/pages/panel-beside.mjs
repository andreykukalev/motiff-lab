// The first system in view stays the first as a panel beside the notes goes and comes back (kit rules, «Открытая панель
// (BP-02)»; E-paper-15), where the pages are taller than the room: their scale follows the notes' width, so only a
// browser's own layout can show it. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** The notes' room on an 11-inch iPad in landscape, with no panel and beside one (`size.panel-width`). */
const WHOLE = { width: 1194, height: 662 };
const BESIDE = { width: 1194 - 376, height: 662 };

/** The bars a view starts from: early in a page, further down, and the page's last system, where a shorter page scrolls back. */
const VIEWS = [{ turning: "pages", size: "width" }, { turning: "scroll", size: "width" }];
const SYSTEMS = [1, 3, 5];

/** The system the view's top crosses, by its first tick, and how far into it. */
const atTop = (page) => page.evaluate(() => window.motiff.placeAt({ y: window.scrollY }));

/** The room given another size, and the page's answer to it over. */
async function resized(page, room) {
    await page.setViewportSize(room);
    await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))));
}

/** The views whose first system changed; `open` opens the score's page in a page of the browser's. */
export async function besideFaults(browser, open) {
    const faults = [];
    for (const view of VIEWS) {
        const page = await browser.newPage({ viewport: BESIDE, hasTouch: true });
        await open(page);
        await page.evaluate(({ svg, timemap, view }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.show({ pages: [svg, svg], timemap, dark: false });
            window.motiff.pageView(view);
        }, { svg: fixture.pages[0], timemap: fixture.timemap, view });
        for (const system of SYSTEMS) {
            const line = await page.evaluate((line) => window.motiff.wholeLine({ line }), system);
            await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), line.top);
            await resized(page, BESIDE);
            const before = await atTop(page);
            for (const [room, says] of [[WHOLE, "the panel gone"], [BESIDE, "the panel back"]]) {
                await resized(page, room);
                const now = await atTop(page);
                if (now?.key !== before?.key) {
                    faults.push(`${view.turning}, system ${system}: the view began at ${before?.key}, ${says}: at ${now?.key}`);
                }
            }
        }
        await page.close();
    }
    return faults;
}
