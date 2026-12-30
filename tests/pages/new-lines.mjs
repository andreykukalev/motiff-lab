// The bar the view began at stays at its top when the notes are laid out on other lines («Тактов в строке», #1348 test 3):
// Verovio lays Für Elise out on two sheets, and the page shows the one and then the other, as the app does (`placeAt`,
// `show`, `standAt`). Run by run.mjs.
import { readFileSync } from "node:fs";
import { A4_LAYOUT } from "../../src/shared/wwwroot/js/score/score-page.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const NOTES = readFileSync(new URL("../contracts/elise.musicxml", import.meta.url), "utf8");
const ROOMS = [{ width: 834, height: 990 }, { width: 1194, height: 662 }];
/** Sheets as wide as «Обычно» has and as two bars in a line take (Platform/PieceSheet.swift). */
export const SHEETS = { usual: 1900, few: 1050 };
/** The lines of a page the view is scrolled to before the other sheet comes: its own top, and lines further down. */
const SYSTEMS = [0, 1, 2, 6];

/** Für Elise on sheets `width` wide, as the app sends the page a piece; `more`: other options of Verovio's. */
export async function laid(width, more = {}) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions({ ...A4_LAYOUT, pageWidth: width, pageHeight: Math.round((width * 297) / 210), ...more });
    toolkit.loadData(NOTES);
    const pages = Array.from({ length: toolkit.getPageCount() }, (_, index) => toolkit.renderToSVG(index + 1));
    return { pages, timemap: toolkit.renderToTimemap({ includeMeasures: true, includeRests: true }) };
}

/** What went wrong with the view standing on line `system` of `shown` as the notes come on `other` and back. */
async function faultsFrom(page, system, shown, other) {
    return page.evaluate(({ system, shown, other }) => {
        const { motiff } = window;
        const faults = [];
        motiff.show(shown);
        const first = motiff.frames().find((bar) => bar.line === system).tick;
        motiff.reveal({ start: first });
        window.scrollTo({ top: system === 0 ? 0 : motiff.wholeLine({ line: system }).top + 1, behavior: "instant" });
        const from = window.scrollY;
        const place = motiff.placeAt({ y: from });
        motiff.show(other);
        motiff.standAt(place);
        const bars = motiff.frames();
        const bar = bars.find((each) => each.tick === place.key);
        const top = bars.find((each) => each.tick === motiff.placeAt({ y: window.scrollY + 1 }).key);
        // A page ends where it ends: its last lines stand as high as its lowest screen has them.
        const lowest = window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 1;
        const across = bar.left >= window.scrollX && bar.left < window.scrollX + window.innerWidth;
        if (!across || bar.staffTop < window.scrollY || bar.staffTop >= window.scrollY + window.innerHeight) faults.push(`bar ${place.key} is out of sight`);
        else if (top.line !== bar.line && !lowest) faults.push(`the view begins at ${top.key}, and bar ${place.key} is lower`);
        motiff.show(shown);
        motiff.standAt(place);
        if (Math.abs(window.scrollY - from) > 1) faults.push(`back on its lines the view stands at ${window.scrollY}, not ${from}`);
        return faults;
    }, { system, shown, other });
}

/**
 * Two pages side by side, the first with the piece's title over its lines: the notes come on other lines, and the view that
 * begins with the first page begins with it again, as does the next one with its own first bar (#1374).
 */
async function sideBySideFaults(page, shown, other) {
    return page.evaluate(({ shown, other }) => {
        const { motiff } = window;
        const faults = [];
        for (const first of [1, 3]) {
            motiff.show(shown);
            motiff.showPage({ page: first });
            const begins = motiff.firstTickOn({ page: first });
            const place = motiff.placeAt({ y: window.scrollY });
            if (place.key !== begins) faults.push(`pages ${first} and ${first + 1} begin at ${place.key}, not ${begins}`);
            motiff.show(other);
            motiff.standAt(place);
            const bar = motiff.frames().find((each) => each.tick === begins);
            if (bar.left < window.scrollX || bar.left >= window.scrollX + window.innerWidth) faults.push(`bar ${begins} of page ${first} is out of sight`);
        }
        return faults;
    }, { shown, other });
}

/**
 * A line brought to a height of the view, where the PDF had it («PDF | Ноты», #1352): the middle of the line that holds the
 * bar stands there, or as near as its page reaches.
 */
async function heightFaults(page, shown, height) {
    return page.evaluate(({ shown, height }) => {
        const { motiff } = window;
        const faults = [];
        motiff.show(shown);
        for (const system of [1, 4, 8]) {
            const { tick } = motiff.frames().find((bar) => bar.line === system);
            const place = { key: tick, fraction: 0.5 };
            if (motiff.standAt({ ...place, y: height }) !== true) faults.push(`line ${system}: no such bar`);
            const from = window.scrollY, stands = motiff.lineAt(place) - from;
            const ends = from <= 0 || from + window.innerHeight >= document.documentElement.scrollHeight - 1;
            if (Math.abs(stands - height) > 1 && !ends) faults.push(`line ${system} stands at ${stands}, not ${height}`);
            if (stands < 0 || stands > window.innerHeight) faults.push(`line ${system} is out of sight`);
        }
        return faults;
    }, { shown, height });
}

/** The places the view lost as the notes came on other lines; `open` opens the score's page in a page of the browser's. */
export async function newLineFaults(browser, open) {
    const faults = [];
    const usual = await laid(SHEETS.usual), few = await laid(SHEETS.few);
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        await page.evaluate(() => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.pageView({ turning: "pages", size: "width" });
        });
        for (const [says, shown, other] of [["fewer bars", usual, few], ["more bars", few, usual]]) {
            for (const system of SYSTEMS) {
                faults.push(...(await faultsFrom(page, system, shown, other)).map((fault) => `${room.width} wide, ${says}, line ${system}: ${fault}`));
            }
        }
        for (const height of [room.height / 3, room.height / 2]) {
            faults.push(...(await heightFaults(page, usual, height)).map((fault) => `${room.width} wide, ${height} down: ${fault}`));
        }
        if (room.width > room.height) {
            await page.evaluate(() => window.motiff.pageView({ turning: "pages", size: "two" }));
            for (const [says, shown, other] of [["fewer bars", usual, few], ["more bars", few, usual], ["the same", usual, usual]]) {
                faults.push(...(await sideBySideFaults(page, shown, other)).map((fault) => `side by side, ${says}: ${fault}`));
            }
        }
        await page.close();
    }
    return faults;
}
