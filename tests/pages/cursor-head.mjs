// The head of the standing cursor lies on no tempo printed at its place (E-pagecursor-10, #1387): where the tempo's words
// stand depends on the engraving and the size of the page, which only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** The notes whole upright, on their side and beside a panel, and in a third of the screen. */
const ROOMS = [{ width: 834, height: 990 }, { width: 1194, height: 662 }, { width: 514, height: 990 }, { width: 375, height: 1024 }];

/** Where the head lies on the tempo or off its place; `open` opens the score's page in a page of the browser's. */
export async function cursorHeadFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const found = await page.evaluate(({ pages, timemap }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.pageView({ turning: "pages", size: "width" });
            window.motiff.show({ pages, timemap });
            window.motiff.playheads({ selection: null, rests: true });
            window.motiff.playing({ tick: 0, playing: false });
            // The phrase is told last, as on a piece just opened: the head standing there keeps off its sign too.
            window.motiff.phraseMarks({ phrases: [{ number: 1, tick: 0, end: 7680, name: "тема", label: "1" }], end: 7680 });
            const line = () => document.querySelector(".ph-black");
            const head = () => {
                const [box, drawn] = [line().getBoundingClientRect(), getComputedStyle(line(), "::after")];
                const [high, wide] = [parseFloat(drawn.height), parseFloat(drawn.width)];
                const bottom = box.bottom - parseFloat(drawn.bottom);
                return { left: box.left + box.width / 2 - wide / 2, right: box.left + box.width / 2 + wide / 2, top: bottom - high, bottom };
            };
            const lies = (one, other) => one.left < other.right && other.left < one.right && one.top < other.bottom && other.top < one.bottom;
            // The number's ink within its line, as high as the font's figures.
            const number = [...document.querySelectorAll("g.tempo text tspan")].filter((part) => /\d/.test(part.textContent) && part.children.length === 0).map((part) => {
                const box = part.getBoundingClientRect();
                return { left: box.left, right: box.right, top: box.top + box.height / 4, bottom: box.top + box.height * 0.8 };
            }).at(-1);
            const signs = () => [...document.querySelectorAll("body > .phrase-sign")].map((sign) => sign.getBoundingClientRect());
            // The first note is under the tempo; the cursor on the first tick after it that is clear of it has its head at its place.
            const seen = [0, 120].map((tick) => {
                if (tick > 0) window.motiff.playing({ tick, playing: false });
                return { tick, on: number !== undefined && lies(head(), number), line: number !== undefined && lies(line().getBoundingClientRect(), number), signs: signs().some((sign) => lies(head(), sign)) };
            });
            window.motiff.playing({ tick: 0, playing: true });
            const playing = line().classList.contains("raised");
            window.motiff.playing({ tick: 960, playing: false });
            return { seen, playing, number: number !== undefined, elsewhere: line().classList.contains("raised") };
        }, { pages: fixture.pages, timemap: fixture.timemap });
        const says = `${room.width} × ${room.height}`;
        if (!found.number) faults.push(`${says}: no tempo is printed, so nothing was checked`);
        for (const { tick, on, line, signs } of found.seen) {
            if (on || line || signs) faults.push(`${says}, at ${tick}: the ${on ? "head" : line ? "line" : "head"} lies on the ${on || line ? "tempo" : "phrase's sign"}`);
        }
        if (found.playing) faults.push(`${says}: the head is lifted while the music plays`);
        if (found.elsewhere) faults.push(`${says}: the head is lifted where there is no tempo`);
        await page.close();
    }
    return faults;
}
