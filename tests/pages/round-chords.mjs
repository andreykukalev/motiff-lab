// The names of «Аккорды по кругу» over the bars of the iPad's score page lie on nothing printed or written there: a
// phrase's number, a bar's number, a note (E-chords-14; #1257), at the sizes of the page a panel beside or under the notes
// leaves. How large a name is depends on the font, which only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [{ width: 1000, height: 808, size: "two" }, { width: 834, height: 700, size: "page" }, { width: 678, height: 700, size: "page" }];

/** The chords of phrases of four bars that start inside a bar, as in «К Элизе»: every third has no name, and some the musician named. */
const BAR = 720;
const PHRASES = Array.from({ length: 8 }, (_, index) => ({ number: index + 1, tick: index * 4 * BAR, end: (index + 1) * 4 * BAR, name: index % 2 === 0 ? "тема" : undefined, label: `${index + 1}` }));
const CHORDS = Array.from({ length: 24 }, (_, index) => ({ tick: index * BAR, text: index % 3 === 2 ? "без имени" : "Am", kind: index % 3 === 2 ? "unnamed" : index % 4 === 0 ? "own" : "chord", now: index === 1 }));

/** Which names lie on what they keep clear of; `open` opens the score's page in a page of the browser's. */
export async function roundChordFaults(browser, open) {
    const faults = [];
    for (const { size, ...viewport } of ROOMS) {
        const page = await browser.newPage({ viewport, hasTouch: true });
        await open(page);
        const found = await page.evaluate(looked, { pages: fixture.pages, timemap: fixture.timemap, phrases: PHRASES, chords: CHORDS, size });
        faults.push(...found.map((words) => `${viewport.width} × ${viewport.height}: ${words}`));
        await page.close();
    }
    return faults;
}

/** In the page: the notes with the phrases and a chord over each of the first bars, and what is wrong with each. */
async function looked({ pages, timemap, phrases, chords, size }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    motiff.pageView({ turning: "pages", size });
    motiff.show({ pages, timemap });
    motiff.phraseMarks({ phrases, end: phrases.at(-1).end });
    motiff.chords({ marks: chords });
    // The page draws the signs again once their fonts are there: that drawing is the one the musician sees.
    await document.fonts.ready;
    await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
    const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ text: `${element.className.baseVal ?? element.className} «${element.textContent.trim()}»`, box: element.getBoundingClientRect() }));
    // Less than a pixel is the rounding of a box, not a mark on another.
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.6 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.6;
    const names = boxes("body > .round-chord");
    const around = [...names, ...boxes("body > .phrase-sign"), ...boxes("#pages :is(g.mNum, g.notehead, g.accid, g.rest, g.beam)")];
    const faults = names.flatMap((name) => around.filter((other) => other !== name && lies(name.box, other.box)).map((other) => `${name.text} on ${other.text}`));
    // Between close systems, with a phrase's name over every fourth bar, some find no room: the panel names them all.
    return names.length >= 2 / 3 * chords.length ? faults : [...faults, `${names.length} of ${chords.length} chords have a place`];
}
