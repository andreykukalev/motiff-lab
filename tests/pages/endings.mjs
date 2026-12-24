// A phrase's number and name keep off the figure of a first or second ending on the iPad's score page (kit rules, «Знак
// своей фразы»; E-repeats-1, #1204), whatever size the page is shown at: the engraved bracket stays, the pencil's words go
// round its figure. Where the words stand depends on the font and on the engraving, which only a browser shows together.
// Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** The whole screen in portrait and on its side, an iPad mini on its side and a third of the screen. */
const ROOMS = [{ width: 1024, height: 1366 }, { width: 834, height: 1194 }, { width: 1194, height: 834 }, { width: 1133, height: 744 }, { width: 375, height: 1024 }];

/** «К Элизе» with a phrase at each of its endings, bars 8, 9, 23 and 24. */
const STARTS = [0, 5280, 5760, 6480, 15840, 16560];
const END = 76_000;
const PHRASES = STARTS.map((tick, index) => ({ number: index + 1, tick, end: STARTS[index + 1] ?? END, name: "тема", label: `${index + 1}` }));

/** The words that lie on an ending's figure; `open` opens the score's page in a page of the browser's. */
export async function endingFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const { figures, over } = await page.evaluate(({ pages, timemap, phrases, end }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.pageView({ turning: "pages", size: "page" });
            window.motiff.show({ pages, timemap, dark: false });
            window.motiff.phraseMarks({ phrases, end });
            const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ text: element.textContent.trim(), box: element.getBoundingClientRect() }));
            const printed = boxes("#pages g.ending text");
            // A word's line is higher than its ink: the blank over and under it may lie on a figure.
            const inked = ({ top, height, left, right }) => ({ left, right, top: top + height / 4, bottom: top + height * 0.9 });
            const lies = (word, figure) => word.left < figure.right && figure.left < word.right && word.top < figure.bottom && figure.top < word.bottom;
            return {
                figures: printed.length,
                over: boxes("body > .phrase-sign:is(.number, .name)").flatMap(({ text, box }) =>
                    printed.filter((figure) => lies(inked(box), figure.box)).map((figure) => `«${text}» on «${figure.text}»`)),
            };
        }, { pages: fixture.pages, timemap: fixture.timemap, phrases: PHRASES, end: END });
        if (figures !== 4) {
            faults.push(`${room.width} × ${room.height}: ${figures} endings drawn, not 4`);
        }
        faults.push(...over.map((words) => `${room.width} × ${room.height}: ${words}`));
        await page.close();
    }
    return faults;
}
