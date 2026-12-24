// The first system in view stays the first as a panel beside or under the notes goes and comes back (kit rules, «Открытая
// панель (BP-02)»; E-paper-15): the pages' scale follows the notes' room, and a taller room cannot scroll as far, so only a
// browser's own layout can show it. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** The notes' room on an 11-inch iPad with a panel open and with it gone: beside them (`size.panel-width`) and under them. */
const ROOMS = {
    landscape: { open: { width: 1194 - 376, height: 662 }, gone: { width: 1194, height: 662 } },
    portrait: { open: { width: 834, height: 430 }, gone: { width: 834, height: 990 } },
};

const VIEWS = [{ turning: "pages", size: "width" }, { turning: "scroll", size: "width" }];
/** The systems a view starts from: early on the first page, further down, and near its end. */
const SYSTEMS = [1, 3, 4];
const PAGES = 4;

/** The fixture's one page as `PAGES` pages of a piece, one after another in time, each with ids of its own. */
export function piece() {
    const [svg] = fixture.pages;
    const held = fixture.timemap.filter((entry) => entry.measureOn !== undefined && svg.includes(` id="${entry.measureOn}"`));
    const next = fixture.timemap.find((entry) => entry.measureOn !== undefined && entry.qstamp > held.at(-1).qstamp);
    const own = (index) => (id) => `${id}_${index}`;
    const pages = [];
    const timemap = [];
    for (let index = 0; index < PAGES; index++) {
        const id = own(index);
        pages.push(svg.replace(/( id="| xlink:href="#)([^"]+)"/g, (_, name, value) => `${name}${id(value)}"`));
        for (const entry of fixture.timemap.filter((each) => each.qstamp < next.qstamp)) {
            const named = Object.fromEntries(["on", "off", "restsOn", "restsOff"].filter((key) => entry[key]).map((key) => [key, entry[key].map(id)]));
            timemap.push({ ...entry, ...named, qstamp: entry.qstamp + index * next.qstamp, ...(entry.measureOn && { measureOn: id(entry.measureOn) }) });
        }
    }
    return { pages, timemap };
}

/** Where the view stands: the system its top crosses, by its first tick, and the scroll. */
const stands = (page) => page.evaluate(() => ({ key: window.motiff.placeAt({ y: window.scrollY })?.key, y: window.scrollY }));

/** The room given another size, and the page's answer to it over. */
async function resized(page, room) {
    await page.setViewportSize(room);
    await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))));
}

/** What went wrong from one place in the notes, as the panel goes and comes back. */
async function faultsFrom(page, system, { open, gone }) {
    await resized(page, open);
    const line = await page.evaluate((line) => window.motiff.wholeLine({ line }), system);
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), line.top);
    await resized(page, open);
    const before = await stands(page);
    if (before.y <= 0) {
        return ["the notes did not scroll, so nothing was checked"];
    }
    await resized(page, gone);
    const alone = await stands(page);
    await resized(page, open);
    const back = await stands(page);
    return [
        ...(alone.key === before.key ? [] : [`the view began at ${before.key}, the panel gone: at ${alone.key}`]),
        ...(back.key === before.key && Math.abs(back.y - before.y) <= 1 ? [] : [`the view stood at ${before.key} (${before.y}), the panel back: at ${back.key} (${back.y})`]),
    ];
}

/**
 * The room held under a page that ends too soon goes as a page is turned, though marks were drawn while it was held: else
 * every later page would scroll into blank paper.
 */
async function heldFaults(page, { open, gone }) {
    const reach = () => page.evaluate(() => document.documentElement.scrollHeight);
    await resized(page, gone);
    await page.evaluate(() => window.motiff.turn({ by: 1 }));
    const own = await reach();
    await page.evaluate(() => window.motiff.showPage({ page: 1 }));
    await resized(page, open);
    const line = await page.evaluate((line) => window.motiff.wholeLine({ line }), SYSTEMS.at(-1));
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), line.top);
    await resized(page, open);
    await resized(page, gone);
    const held = await reach();
    await page.evaluate(() => window.motiff.draw({ marks: [] }));
    await page.evaluate(() => window.motiff.turn({ by: 1 }));
    const after = await reach();
    return [
        ...(held > own ? [] : ["no room was held, so nothing was checked"]),
        ...(after === own ? [] : [`the pages reach ${own}, and ${after} after the room held under one of them`]),
    ];
}

/** The views whose first system changed; `open` opens the score's page in a page of the browser's. */
export async function besideFaults(browser, open) {
    const faults = [];
    const shown = piece();
    for (const [side, rooms] of Object.entries(ROOMS)) {
        for (const view of VIEWS) {
            const page = await browser.newPage({ viewport: rooms.open, hasTouch: true });
            await open(page);
            await page.evaluate(({ shown, view }) => {
                window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
                window.motiff.show({ ...shown, dark: false });
                window.motiff.pageView(view);
            }, { shown, view });
            for (const system of SYSTEMS) {
                faults.push(...(await faultsFrom(page, system, rooms)).map((fault) => `${side}, ${view.turning}, system ${system}: ${fault}`));
            }
            if (side === "portrait" && view.turning === "pages") {
                faults.push(...(await heldFaults(page, rooms)).map((fault) => `${side}, ${view.turning}: ${fault}`));
            }
            await page.close();
        }
    }
    return faults;
}
