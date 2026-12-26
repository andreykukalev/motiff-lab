// The places the app shows in the notes (`highlight`: the beginning's returns, the bars an answer names) are to be seen on
// the iPad's score page: a dashed frame in the app's colour round the staves of each, off the screen's first page too, where
// the first comes into view; in the light and the dark theme, over hidden notes, and gone from the page of sight-reading
// (E-beginning-5, E-links-3, E-closed-9). Whether a mark is drawn at all only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [
    { width: 1000, height: 808, turning: "pages", size: "two", colorScheme: "light" },
    { width: 834, height: 900, turning: "pages", size: "page", colorScheme: "dark" },
    { width: 600, height: 700, turning: "scroll", size: "page", colorScheme: "dark" },
];

/** Over the falling notes the sheet of notes has this share of the room held wide (`PolkaLaneMeasure.sheetWide`). */
const LANES_SHARE = 0.31;

/** The fixture's page and, as the page after it, the same again with ids of its own: a place can be off the screen. */
function twoPages() {
    const [first] = fixture.pages;
    const bars = (first.match(/class="measure/g) ?? []).length;
    const end = fixture.timemap.filter(({ measureOn }) => measureOn !== undefined)[bars].qstamp;
    const own = (id) => `next-${id}`;
    const played = fixture.timemap.filter(({ qstamp }) => qstamp < end);
    const again = played.map((moment) => ({
        ...moment, qstamp: moment.qstamp + end,
        ...(moment.on && { on: moment.on.map(own) }), ...(moment.off && { off: moment.off.map(own) }), ...(moment.measureOn && { measureOn: own(moment.measureOn) }),
    }));
    return {
        pages: [first, first.replace(/\bid="/g, 'id="next-').replace(/href="#/g, 'href="#next-')],
        timemap: [...played, ...again], end: end * 480,
    };
}

/** What is wrong with the frames; `open` opens the score's page in a page of the browser's. */
export async function shownPlaceFaults(browser, open) {
    const faults = [];
    for (const { width, height, colorScheme, turning, size } of ROOMS) {
        const page = await browser.newPage({ viewport: { width, height }, hasTouch: true, colorScheme });
        await open(page);
        const found = await page.evaluate(looked, { ...twoPages(), view: { turning, size } });
        faults.push(...found.map((words) => `${width} × ${height}, ${turning}, ${colorScheme}: ${words}`));
        await page.close();
        for (const how of ["highlight", "reveal"]) {
            const seen = await seenAfterLanes(browser, open, { width, height, turning, size }, how);
            faults.push(...(seen ? [] : [`${width} × ${height}, ${turning}: «Падающие ноты» closed by \`${how}\`, the place is not on the screen`]));
        }
    }
    const [before, beside] = await topsAfterLarge(browser, open);
    faults.push(...(Math.abs(before - beside) <= 1 ? [] : [`a panel under the notes long after «Ноты крупно» moves them from ${before} to ${beside}`]));
    return faults;
}

/**
 * The view's top after a place in view already was shown under «Ноты крупно» as its notes, whose closing changes no room, and
 * again once a panel under the notes came and went: it moves nothing (E-paper-15).
 */
async function topsAfterLarge(browser, open) {
    const page = await browser.newPage({ viewport: { width: 834, height: 990 }, hasTouch: true });
    await open(page);
    await page.evaluate(({ pages, timemap }) => {
        const { motiff } = window;
        window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
        motiff.pageView({ turning: "pages", size: "width" });
        motiff.show({ pages, timemap });
        window.scrollTo({ top: 120, behavior: "instant" });
    }, twoPages());
    await page.waitForTimeout(300);
    await page.evaluate(() => {
        const { motiff } = window;
        motiff.focus({ open: true });
        motiff.reveal({ start: 14400 });
        motiff.focus({ open: false });
    });
    const before = await page.evaluate(() => window.scrollY);
    await page.waitForTimeout(1200);
    for (const height of [430, 990]) {
        await page.setViewportSize({ width: 834, height });
        await page.waitForTimeout(300);
    }
    const after = await page.evaluate(() => window.scrollY);
    await page.close();
    return [before, after];
}

/** Whether a place far down, gone to on the sheet over the falling notes, is on the screen once their window has closed. */
async function seenAfterLanes(browser, open, { width, height, turning, size }, how) {
    const page = await browser.newPage({ viewport: { width, height: Math.round(height * LANES_SHARE) }, hasTouch: true });
    await open(page);
    await page.evaluate(({ pages, timemap, end, view, how: way }) => {
        const { motiff } = window;
        window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
        motiff.pageView({ turning: "scroll", size: "width" });
        motiff.show({ pages, timemap });
        motiff.highlight({ places: [{ onset: 1.5 * end, end: 1.5 * end + 1440, noteIds: [] }], scroll: way === "highlight" });
        if (way === "reveal") {
            motiff.reveal({ start: 1.5 * end });
        }
        motiff.pageView(view);
    }, { ...twoPages(), view: { turning, size }, how });
    await page.setViewportSize({ width, height });
    await page.waitForTimeout(600);
    const seen = await page.evaluate(() => {
        const box = document.querySelector("body > .ring").getBoundingClientRect();
        return box.top >= 0 && box.bottom <= innerHeight && box.left >= 0 && box.right <= innerWidth;
    });
    await page.close();
    return seen;
}

/** In the page: the last bars and the first ones shown, as an answer's bars and with their notes named, and what is wrong. */
async function looked({ pages, timemap, end, view }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    motiff.pageView(view);
    motiff.show({ pages, timemap });
    const drawn = () => new Promise((resolve) => setTimeout(resolve, 600));
    const faults = [];
    const bar = 720;
    const named = (start, end) => timemap.flatMap(({ on = [], qstamp }) => (qstamp * 480 >= start && qstamp * 480 < end ? on : []));
    const place = (onset, end, noteIds = []) => ({ onset, end, noteIds });
    const frames = () => [...document.querySelectorAll("body > .ring")].map((element) => ({ style: getComputedStyle(element), box: element.getBoundingClientRect() }));
    const colour = Object.assign(document.body.appendChild(document.createElement("i")), { style: "color: var(--polka-color-app)" });
    const app = getComputedStyle(colour).color;
    const seen = (when, least) => {
        const shown = frames().filter(({ style, box }) => style.display !== "none" && style.visibility === "visible" && box.width > 40 && box.height > 40);
        if (shown.length < least) {
            faults.push(`${when}: ${shown.length} frames to be seen of at least ${least}`);
        }
        if (shown.some(({ style }) => style.borderTopStyle !== "dashed" || style.borderTopColor !== app || Number.parseFloat(style.borderTopWidth) < 1)) {
            faults.push(`${when}: a frame is not a dashed line in the app's colour`);
        }
        return shown;
    };

    // The end of the piece first, off the screen as it opens where one page is seen: an answer's bars, with no notes named.
    const answered = motiff.highlight({ places: [place(2 * end - 2 * bar, 2 * end), place(0, 2 * bar)], scroll: true });
    await drawn();
    const [first] = seen("an answer's bars", 2);
    if (first === undefined || first.box.top < 0 || first.box.bottom > innerHeight || first.box.left < 0 || first.box.right > innerWidth) {
        faults.push("the first place is not on the screen");
    }
    if (answered !== frames().length) {
        faults.push(`the page says ${answered} frames of ${frames().length}`);
    }

    // Bars where the left hand rests are bars of both staves, as high as the others.
    motiff.highlight({ places: [place(0, bar), place(bar, 2 * bar)], scroll: false });
    const [resting, playing] = seen("a bar with a resting hand", 2).map(({ box }) => box.height);
    if (Math.abs(resting - playing) > resting / 4) {
        faults.push(`a bar with a resting hand is framed ${resting} high, the next one ${playing}`);
    }

    // The beginning and its return, with their notes; the same with the return hidden, which its staff's frame stands for.
    const [start, back] = [place(0, 2 * bar, named(0, 2 * bar)), place(8 * bar, 10 * bar, named(8 * bar, 10 * bar))];
    motiff.highlight({ places: [start, back], scroll: false });
    seen("the beginning and its return", 2);
    motiff.closed({ notes: back.noteIds, start: back.onset, end: back.end });
    seen("the return's notes hidden", 2);
    motiff.closed({});

    motiff.concert({ on: true });
    if (frames().some(({ style }) => style.display !== "none")) {
        faults.push("a frame shows while sight-reading");
    }
    motiff.concert({ on: false });
    if (motiff.highlight({ places: [], scroll: false }) !== 0 || frames().length > 0) {
        faults.push("a frame stays after its places are gone");
    }
    return faults;
}
