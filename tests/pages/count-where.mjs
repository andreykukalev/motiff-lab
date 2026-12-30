// «Счёт над нотами», «Начало страницы» on the iPad's score page (canvas TL-03; Scripts/score/ipad-page/page-count.ts): while the
// pages turn, each page's first line is counted; in «Лентой» the line at the screen's top, which follows the scroll; and a
// line where the count changes from there to its end. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Which counts are not where they should be; `open` opens the score's page in a page of the browser's. */
export async function countWhereFaults(browser, open) {
    const page = await browser.newPage({ viewport: { width: 1100, height: 808 }, hasTouch: true });
    try {
        await open(page);
        return await page.evaluate(looked, { pages: fixture.pages, timemap: fixture.timemap });
    } finally {
        await page.close();
    }
}

/** In the page: a mark at every bar's start, and which of them are seen. */
async function looked({ pages, timemap }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    const drawn = () => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
    const found = [];
    const seen = () => [...document.querySelectorAll("body > .count-mark")].filter((mark) => getComputedStyle(mark).visibility === "visible").map((mark) => Number(mark.textContent));
    const is = (what, bars) => {
        const wanted = bars.map((bar) => bar.tick);
        if (wanted.length === 0 || JSON.stringify(seen()) !== JSON.stringify(wanted)) found.push(`${what}: ${JSON.stringify(seen())}, wanted ${JSON.stringify(wanted)}`);
    };
    const pageOf = (bar) => [...document.querySelectorAll("#pages > .page")].findIndex((page) => {
        const box = page.getBoundingClientRect();
        return bar.left >= box.left + window.scrollX - 1 && bar.right <= box.right + window.scrollX + 1 && bar.top >= box.top + window.scrollY && bar.top < box.bottom + window.scrollY;
    });

    motiff.pageView({ turning: "pages", size: "page" });
    motiff.show({ pages, timemap });
    await drawn();
    let bars = motiff.frames();
    const marks = bars.map((bar) => ({ at: bar.tick, text: String(bar.tick), kind: "beat" }));
    const firstLine = (page) => Math.min(...bars.filter((bar) => pageOf(bar) === page).map((bar) => bar.line));
    const change = bars.find((bar, index) => bar.line === 1 && bars[index - 1]?.line === 1);
    motiff.count({ marks, changes: [change.tick], top: true });
    is("the pages' first lines and the change", bars.filter((bar) => bar.line === firstLine(pageOf(bar)) || (bar.line === change.line && bar.tick >= change.tick)));

    motiff.pageView({ turning: "scroll", size: "page" });
    // Room to scroll to under the only page.
    motiff.inset({ bottom: 600 });
    await drawn();
    bars = motiff.frames();
    const from = (line) => bars.filter((bar) => bar.line === line || (bar.line === change.line && bar.tick >= change.tick));
    window.scrollTo(0, 0);
    await drawn();
    is("the strip's top line", from(0));
    window.scrollTo(0, bars.find((bar) => bar.line === 2).staffTop - 60);
    await drawn();
    is("the line at the top once scrolled to", from(2));
    motiff.count({ marks });
    is("the whole piece", bars);
    return found;
}
