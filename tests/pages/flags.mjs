// The bookmarks' flags on the iPad's score page (kit rules, «Закладка в нотах»; canvas NT-02; NT-02 of #1440): one by the number of
// the phrase it starts with and one alone at any other place, 20 wide, clear of the numbers, the names and each other;
// drawn once for bookmarks that start together, and gone with them. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [{ width: 1024, height: 1366 }, { width: 1194, height: 834 }, { width: 375, height: 1024 }];
const STARTS = [0, 5280, 11_520];
const PHRASES = STARTS.map((tick, index) => ({ number: index + 1, tick, end: STARTS[index + 1] ?? 20_160, name: index === 1 ? "вторая тема" : "", label: `${index + 1}` }));
/** On the first two phrases, on bar 4 and inside bar 12, which are no phrase's start. */
const FLAGS = [0, 5280, 3840, 8640 + 360];

/** What is wrong with the flags; `open` opens the score's page in a page of the browser's. */
export async function flagFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const { answered, flags, over, beside, presses, left } = await page.evaluate(async ({ pages, timemap, phrases, ticks }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.pageView({ turning: "pages", size: "page" });
            window.motiff.show({ pages, timemap });
            window.motiff.phraseMarks({ phrases, end: 76_000 });
            const answered = window.motiff.bookmarks({ ticks: [...ticks, ticks[0]] });
            await document.fonts.ready;
            await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
            const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => element.getBoundingClientRect());
            const lies = (one, other) => one.left < other.right && other.left < one.right && one.top < other.bottom && other.top < one.bottom;
            const [flags, words] = [boxes("body > .phrase-sign.flag"), boxes("body > .phrase-sign:is(.number, .name)")];
            const numbers = boxes("body > .phrase-sign.number");
            const middle = (box) => box.top + box.height / 2;
            const seen = {
                answered, flags: flags.map(({ width }) => width),
                over: flags.filter((flag, index) => [...words, ...flags.slice(index + 1)].some((word) => lies(flag, word))).length,
                // The first two phrases' flags: right after the number, on its line.
                beside: numbers.slice(0, 2).filter((number) => flags.some((flag) => Math.abs(middle(flag) - middle(number)) < 1 && flag.left - number.right > 0 && flag.left - number.right < 12)).length,
                presses: getComputedStyle(document.querySelector("body > .phrase-sign.flag")).pointerEvents,
            };
            window.motiff.bookmarks({ ticks: [] });
            return { ...seen, left: boxes("body > .phrase-sign.flag").length };
        }, { pages: fixture.pages, timemap: fixture.timemap, phrases: PHRASES, ticks: FLAGS });
        const at = `${room.width} × ${room.height}`;
        if (answered !== FLAGS.length || flags.length !== FLAGS.length || flags.some((width) => width !== 20)) {
            faults.push(`${at}: ${answered} flags answered and ${flags.join(", ")} wide drawn, not ${FLAGS.length} of 20`);
        }
        if (over > 0 || beside !== 2) {
            faults.push(`${at}: ${over} flags lie on a sign, ${beside} of 2 stand by their number`);
        }
        if (presses !== "none" || left > 0) {
            faults.push(`${at}: a flag takes a press (${presses}), or stays without its bookmark (${left})`);
        }
        await page.close();
    }
    return faults;
}
