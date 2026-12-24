// Only whole systems at the foot of the notes while the panels are away (kit rules, «Только целые строки»; canvas BP-11;
// E-paper-26): clean paper over the system the foot cuts, wherever the notes were scrolled to, a touch of it the paper's, and
// the next screen beginning with that system. The rule: tests/shared/cut-line.test.mjs. Run by run.mjs.
import { piece } from "./panel-beside.mjs";

/** The notes' room of an 11-inch iPad: portrait, and landscape, where «Лентой» lays two pages to a row. */
const ROOMS = [{ width: 834, height: 990 }, { width: 1194, height: 662 }];
const VIEWS = [{ turning: "pages", size: "width" }, { turning: "scroll", size: "width" }];
const SCROLLS = [0, 37, 180, 260];

/** The notes at rest: past the time the paper waits. */
const rest = (page) => page.evaluate(() => {
    const wait = Number.parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--polka-motion-panel"));
    return new Promise((done) => setTimeout(() => requestAnimationFrame(() => done()), wait + 120));
});

/**
 * What of the systems in view is seen, in the window's pixels: each from top to foot, whether the view's foot cuts it, and
 * whether paper lies over its middle or over any of a whole one.
 */
const seen = (page) => page.evaluate(() => {
    const slack = Number.parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--polka-space-sm"));
    const papers = [...document.querySelectorAll(".cut-line")].map((paper) => paper.getBoundingClientRect());
    return [...document.querySelectorAll("#pages g.system")].flatMap((system, line) => {
        const box = system.getBoundingClientRect();
        const { top, bottom } = window.motiff.wholeLine({ line });
        const [from, to] = [top - window.scrollY, bottom - window.scrollY - slack];
        if (box.right <= 0 || box.left >= innerWidth || to <= 0 || from >= innerHeight) {
            return [];
        }
        const x = (box.left + box.right) / 2;
        const over = papers.filter((paper) => paper.left <= x && paper.right >= x);
        return [{ line, whole: from >= -1 && to <= innerHeight, cut: to > innerHeight, from, bare: !over.some((paper) => paper.top < to - 1), hidden: over.some((paper) => paper.top <= from + slack * 2 && paper.bottom >= innerHeight - 1) }];
    });
});

async function faultsAt(page, scroll) {
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), scroll);
    await rest(page);
    const systems = await seen(page);
    const faults = systems.flatMap(({ line, whole, cut, bare, hidden }) => [
        ...(whole && !bare ? [`system ${line}, whole, has paper over it`] : []),
        ...(cut && !hidden ? [`system ${line} is cut at the foot`] : []),
    ]);
    const cut = systems.find((system) => system.cut);
    return { faults, cut };
}

/** With the panels there nothing is covered; the paper goes as the notes scroll and as the panels come back. */
async function papers(page) {
    return page.evaluate(() => document.querySelectorAll(".cut-line").length);
}

/** What went wrong in one view of the notes; `open` as in the other checks. */
async function faultsOf(page, view) {
    const faults = [];
    let checked = null;
    if ((await papers(page)) !== 0) {
        faults.push("paper with the panels in view");
    }
    await page.evaluate(() => window.motiff.onlyWholeLines({ on: true }));
    for (const scroll of SCROLLS) {
        const at = await faultsAt(page, scroll);
        faults.push(...at.faults.map((fault) => `scrolled ${scroll}: ${fault}`));
        checked ??= at.cut && { ...at.cut, scroll };
    }
    if (checked === null || checked === undefined) {
        return [...faults, "no system was cut, so nothing was checked"];
    }
    await faultsAt(page, checked.scroll);
    const { width, height } = page.viewportSize();
    await page.evaluate(() => (window.told.length = 0));
    await page.touchscreen.tap(width / 4, height - 4);
    const told = (await page.evaluate(() => window.told)).flatMap(Object.keys).filter((kind) => ["blank", "place", "chosen", "cleared"].includes(kind));
    if (told.join() !== "blank") {
        faults.push(`a touch of the paper told: ${told.join(", ") || "nothing"}`);
    }
    if (view.turning === "pages") {
        await page.evaluate(() => window.motiff.turn({ by: 1 }));
        await rest(page);
        const next = (await seen(page)).find(({ line }) => line === checked.line);
        if (next === undefined || !next.whole) {
            faults.push(`the next screen does not show system ${checked.line} whole`);
        }
    }
    await page.evaluate(() => window.motiff.onlyWholeLines({ on: false }));
    if ((await papers(page)) !== 0) {
        faults.push("paper left with the panels back");
    }
    return faults;
}

/** What went wrong in every view and room; `open` opens the score's page in a page of the browser's. */
export async function cutFaults(browser, open) {
    const faults = [];
    const shown = piece();
    for (const room of ROOMS) {
        for (const view of VIEWS) {
            const page = await browser.newPage({ viewport: room, hasTouch: true });
            await open(page);
            await page.evaluate(({ shown, view }) => {
                window.told = [];
                window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
                const kit = { select: "touch", tap: true, handles: false };
                window.motiff.show({ ...shown, dark: false });
                window.motiff.input({ touch: kit, pen: kit, places: true });
                window.motiff.mode({ name: "select" });
                window.motiff.pageView(view);
            }, { shown, view });
            faults.push(...(await faultsOf(page, view)).map((fault) => `${room.width} × ${room.height}, ${view.turning}: ${fault}`));
            await page.close();
        }
    }
    return faults;
}
