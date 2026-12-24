// The names and digits at noteheads on the iPad's score page keep clear of the notes, of each other and of what the
// musician wrote, and what the musician wrote keeps clear of their own digits (E-fingers-23, 25; #1256), at every size
// the page is shown at. How large a digit or a name is depends on the font, which only a browser shows. And none shows
// through the next page's top half (`#ahead`). Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Two pages side by side on a large iPad and beside a panel, a page upright, and a page in half the screen. */
const ROOMS = [{ width: 1376, height: 808, size: "two" }, { width: 1000, height: 808, size: "two" }, { width: 1032, height: 1088, size: "page" }, { width: 678, height: 700, size: "page" }];

/** Phrases of four bars over the bars of the fixture, every third without a name. */
const BARS = 2880;
const PHRASES = Array.from({ length: 8 }, (_, index) => ({ number: index + 1, tick: index * BARS, end: (index + 1) * BARS, name: index % 3 === 2 ? undefined : "тема", label: `${index + 1}` }));

/** Which marks lie on what they keep clear of; `open` opens the score's page in a page of the browser's. */
export async function headMarkFaults(browser, open) {
    const faults = [];
    for (const { size, ...viewport } of ROOMS) {
        const page = await browser.newPage({ viewport, hasTouch: true });
        await open(page);
        const found = await page.evaluate(looked, { pages: fixture.pages, timemap: fixture.timemap, phrases: PHRASES, size });
        faults.push(...found.map((words) => `${viewport.width} × ${viewport.height}: ${words}`));
        await page.close();
    }
    const page = await browser.newPage({ viewport: { width: 1024, height: 768 }, hasTouch: true });
    await open(page);
    faults.push(...await page.evaluate(underAhead, { pages: fixture.pages, timemap: fixture.timemap }));
    await page.close();
    return faults;
}

/** In the page: names drawn while the next page's top half stands over this one, and those that show through it. */
function underAhead({ pages, timemap }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    // The next page is the same one with ids of its own, so the names go to the notes of the page in view.
    const next = pages.map((page) => page.replace(/( id="|href="#)/g, "$1next-"));
    motiff.show({ pages: [...pages, ...next], timemap, dark: false });
    motiff.pageView({ turning: "pages", size: "width", ahead: true });
    motiff.turn({ by: 1 }); // to the page's last screen
    motiff.turn({ by: 1 }); // the half
    motiff.anchors({ names: [...document.querySelectorAll("#pages g.note:not([id^=next-])")].map(({ id }) => ({ id, text: "соль¹" })) });
    const half = document.getElementById("ahead");
    if (half === null) {
        return ["the next page's top half does not show"];
    }
    const { left, right, top, bottom } = half.getBoundingClientRect();
    const middles = [...document.querySelectorAll("body > .head-mark")].map((mark) => {
        mark.style.pointerEvents = "auto"; // so the point asked for finds the marks too
        const box = mark.getBoundingClientRect();
        return { x: (box.left + box.right) / 2, y: (box.top + box.bottom) / 2 };
    }).filter(({ x, y }) => x > left && x < right && y > Math.max(top, 0) && y < bottom);
    const through = middles.filter(({ x, y }) => !half.contains(document.elementFromPoint(x, y)));
    return middles.length > 0 && through.length === 0 ? [] : [`${through.length} of ${middles.length} names show through the next page's top half`];
}

/** In the page: the notes with the phrases, the app's marks and then the musician's own digits, and what is wrong with each. */
async function looked({ pages, timemap, phrases, size }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    motiff.pageView({ turning: "pages", size });
    motiff.show({ pages, timemap, dark: false });
    motiff.phraseMarks({ phrases, end: phrases.at(-1).end });
    const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ text: `${element.className.baseVal ?? element.className} «${element.textContent.trim()}»`, box: element.getBoundingClientRect() }));
    // Less than a pixel is the rounding of a box, not a mark on another.
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.6 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.6;
    const met = (marks, others) => marks.flatMap((mark) => others.filter((other) => other !== mark && lies(mark.box, other.box)).map((other) => `${mark.text} on ${other.text}`));
    const NOTES = "#pages :is(g.notehead, g.accid, g.rest)";
    const SIGNS = "body > .phrase-sign:is(.number, .name)";
    const settled = async () => {
        // The page draws the marks again once their fonts are there: that drawing is the one the musician sees.
        await document.fonts.ready;
        await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
    };
    const ids = [...document.querySelectorAll("#pages g.note")].map((note) => note.id);
    const digits = ids.map((id, index) => ({ id, text: String(index % 5 + 1) }));
    const none = { notes: false, own: [], suggested: [], differ: [] };

    motiff.anchors({ names: ids.filter((_, index) => index % 7 === 0).map((id) => ({ id, text: "соль¹" })) });
    motiff.fingering({ ...none, suggested: digits });
    await settled();
    const marks = boxes("body > .head-mark");
    const faults = met(marks, [...marks, ...boxes(NOTES), ...boxes("body > .phrase-sign")]);
    if (marks.length < ids.length / 2) {
        faults.push(`${marks.length} of the app's marks drawn at ${ids.length} notes`);
    }

    motiff.anchors({ names: [] });
    // At a third of the upper staff's notes: with one at every note of a short bar a number finds no clear place in it, and
    // where the system above hangs down to it is another rule's (E-phrase-name-4).
    const upper = (id) => document.getElementById(id).closest("g.measure").querySelector("g.staff") === document.getElementById(id).closest("g.staff");
    const written = digits.filter(({ id }) => upper(id)).filter((_, index) => index % 3 === 2);
    motiff.fingering({ ...none, own: written });
    await settled();
    const own = boxes("body > .head-mark.own");
    // A word's line is higher than its ink, and between close systems the page counts the ink alone.
    const { inkOf } = await import("/score/ipad-page/page-phrase-elements.js");
    const words = [...document.querySelectorAll(SIGNS)].map((sign) => {
        const [{ left, right, top }, ink] = [sign.getBoundingClientRect(), inkOf(sign)];
        return { text: `${sign.className} «${sign.textContent}»`, box: { left, right, top: top + ink.top, bottom: top + ink.bottom } };
    });
    faults.push(...met(words, own));
    if (own.length !== written.length || boxes("body > .phrase-sign.number").length !== phrases.length) {
        faults.push(`${own.length} own digits and ${boxes("body > .phrase-sign.number").length} numbers drawn, not ${written.length} and ${phrases.length}`);
    }

    // Hidden, drawn anew meanwhile, and shown again: a digit without a size has no place.
    motiff.layers({ hidden: ["fingering"] });
    motiff.fingering({ ...none, own: written });
    motiff.layers({ hidden: [] });
    const moved = boxes("body > .head-mark.own").filter(({ box }, index) => Math.abs(box.left - own[index].box.left) + Math.abs(box.top - own[index].box.top) > 1);
    return moved.length === 0 ? faults : [...faults, `${moved.length} own digits elsewhere after they were hidden and shown`];
}
