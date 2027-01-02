// The sheet over «Падающие ноты» (behavior.md, 4.4.9): the two lines on the screen stand whole over the panel and nothing of a third,
// the lines of two pages one under another as on one page; a finger on the panel's edge has the notes laid out once, and let go they
// are as large as the app carried them; playing, the line played is the upper one; the cursor's line scrolled away is told. Run by run.mjs.
import { piece } from "./panel-beside.mjs";

const ROOMS = { wide: { width: 1194, height: 654 }, tall: { width: 834, height: 950 } };
const wait = (page, ms) => page.evaluate((time) => new Promise((done) => setTimeout(done, time)), ms);

/** The lines with their staves in the view, by their first tick, each with how much of its staves is seen, and the view itself. */
const seen = (page) => page.evaluate(() => {
    const lines = new Map();
    for (const bar of window.motiff.frames()) {
        const line = lines.get(bar.line) ?? { tick: bar.tick, top: Infinity, bottom: -Infinity };
        lines.set(bar.line, { tick: Math.min(line.tick, bar.tick), top: Math.min(line.top, bar.top - window.scrollY), bottom: Math.max(line.bottom, bar.bottom - window.scrollY) });
    }
    const inView = [...lines.values()].filter((line) => line.bottom > 0 && line.top < window.innerHeight).sort((one, other) => one.top - other.top);
    return { lines: inView, width: document.querySelector("#pages > .page").getBoundingClientRect().width, height: window.innerHeight };
});

async function faultsIn(page, shape) {
    const room = ROOMS[shape];
    const faults = [];
    const fault = (what) => { faults.push(`${shape}: ${what}`); };
    const resized = async (height) => {
        await page.setViewportSize({ width: room.width, height: Math.round(height) });
        await wait(page, 60);
    };
    const notesRoom = (share) => Math.min(share * room.width, room.height);
    const { pages, timemap } = piece();
    await resized(room.height);
    await page.evaluate((given) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => { if (message.fall) window.told.push(message.fall.tick); } } } };
        window.motiff.show(given);
        window.motiff.pageView({ turning: "pages", size: "width", ahead: false });
    }, { pages, timemap });
    const starts = await page.evaluate(() => {
        const frames = window.motiff.frames();
        return frames.filter((bar, index) => index === 0 || bar.line !== frames[index - 1].line).map((bar) => bar.tick);
    });
    const whole = async (upper, what) => {
        const { lines, height } = await seen(page);
        const index = starts.indexOf(upper);
        if (lines.length !== 2 || lines[0].tick !== upper || lines[1].tick !== starts[index + 1]) fault(`${what}: ${JSON.stringify(lines.map((line) => line.tick))} in view, not ${upper} and the next`);
        else if (lines[0].top < 8 || lines[1].bottom > height - 8) fault(`${what}: cut, ${JSON.stringify(lines)} in ${height}`);
    };
    const open = async (at) => {
        await page.evaluate(() => window.motiff.pageView({ turning: "pages", size: "width", ahead: false }));
        await resized(room.height);
        const sheet = await page.evaluate((tick) => window.motiff.fallLines(tick === null ? {} : { at: tick }), at);
        await resized(notesRoom(shape === "tall" ? sheet.two : Math.min(sheet.two, sheet.most)));
        await page.evaluate((fall) => window.motiff.pageView({ turning: "scroll", size: "width", ahead: false, fall }), shape);
        return sheet;
    };
    // Every line with the next, those at a page's end too.
    for (const start of starts.slice(0, 6)) {
        await open(start);
        await whole(start, `opened at ${start}`);
    }
    await open(starts.at(-1));
    await whole(starts.at(-2), "the last line");

    await open(starts[1]);
    const hold = await page.evaluate(() => window.motiff.fallHold({ on: true }));
    await wait(page, 450);
    const before = await seen(page);
    await resized(notesRoom(hold.most));
    const held = await seen(page);
    if (Math.abs(held.width - before.width) > 1 || Math.abs(held.lines[0].top - before.lines[0].top) > 1) fault(`held, the notes were laid out anew: ${before.width} to ${held.width}`);
    if (Math.abs(before.width / room.width - hold.share) > 0.002) fault(`the share told is ${hold.share}, the sheet's ${before.width / room.width}`);
    for (const high of [hold.line, (hold.line + hold.most) / 2, hold.most * 0.98]) {
        const at = notesRoom(high) / room.width;
        const next = Math.max(1, hold.stops.findIndex((stop) => stop.room >= at - 1e-6));
        const [low, top] = [hold.stops[next - 1], hold.stops[next]];
        const share = shape === "tall" ? 1 : low.share + (top.share - low.share) * Math.min(1, Math.max(0, (at - low.room) / (top.room - low.room)));
        await resized(notesRoom(high));
        await page.evaluate(() => window.motiff.fallHold({ on: false }));
        const now = await seen(page);
        if (Math.abs(now.width / room.width - share) > 0.004) fault(`let go at ${Math.round(high * room.width)} the sheet is ${now.width / room.width} wide, carried ${share}`);
        if (now.lines[0]?.tick !== starts[1]) fault(`let go at ${Math.round(high * room.width)}, another line is the upper one`);
    }

    await open(starts[0]);
    await page.evaluate(([tick, next]) => {
        window.motiff.playing({ tick, playing: false });
        window.motiff.playing({ tick: next, playing: true, follow: true });
    }, [starts[0], starts[3]]);
    await wait(page, 500);
    await whole(starts[3], "played on the fourth line");
    await page.evaluate((tick) => {
        window.motiff.playing({ tick, playing: false });
        window.told = [];
        window.scrollTo(0, 0);
    }, starts[3]);
    await wait(page, 100);
    const told = await page.evaluate(() => window.told);
    if (told.at(-1) !== starts[0]) fault(`scrolled away from the cursor the app is told ${JSON.stringify(told)}, not ${starts[0]}`);

    // Lines cut by a scroll, and two touches of the edge while the height is already that of two: they stand whole again.
    await open(starts[1]);
    await page.evaluate(() => { window.scrollBy(0, 60); });
    await wait(page, 100);
    await page.evaluate(() => {
        window.motiff.fallLines({});
        window.motiff.fallHold({ on: false, stand: true });
    });
    await wait(page, 450);
    const again = (await seen(page)).lines[0]?.tick;
    await whole(again, "asked for again at the same height");

    // The cursor on the cut second line, and the finger lets go where it is whole: the notes do not go on to it after the finger.
    const tight = await open(starts[1]);
    const low = Math.min(tight.two, tight.most);
    await resized(notesRoom((tight.line + low) / 2));
    await page.evaluate((tick) => { window.motiff.playing({ tick, playing: false }); }, starts[2]);
    await page.evaluate(() => { window.motiff.fallHold({ on: true }); });
    await wait(page, 450);
    // Under the finger the room is that over the lowest panel, and let go it is lower.
    await resized(notesRoom(low) + 40);
    await resized(notesRoom(low));
    await page.evaluate(() => { window.scrollBy(0, 1); });
    await wait(page, 100);
    const led = await seen(page);
    await page.evaluate(() => { window.motiff.fallHold({ on: false }); });
    await wait(page, 450);
    const rests = await seen(page);
    if (led.lines[0]?.tick !== starts[1]) fault(`led with the cursor on the cut line, ${led.lines[0]?.tick} is the upper one`);
    if (rests.lines[0]?.tick !== starts[1]) fault(`let go, the notes went on to ${rests.lines[0]?.tick}`);

    // The cursor's line partly cut is in sight: «Назад к такту…» is not there, and the line of the lanes is its own.
    await open(starts[1]);
    await page.evaluate((tick) => {
        window.motiff.playing({ tick, playing: false });
        window.told = [];
        window.scrollBy(0, 40);
    }, starts[1]);
    await wait(page, 100);
    const cut = (await page.evaluate(() => window.told)).at(-1) ?? null;
    if (cut !== null) fault(`the cursor's line a little cut, the app is told ${cut}`);

    // Engraved anew after a finger led the edge: the lines are measured again.
    await page.evaluate(() => { window.motiff.fallHold({ on: true }); });
    await page.evaluate((given) => { window.motiff.show(given); }, { pages, timemap });
    await page.evaluate(() => {
        window.motiff.fallHold({ on: false });
        window.motiff.fallLines({});
        window.motiff.fallHold({ on: false });
    });
    await wait(page, 450);
    await whole((await seen(page)).lines[0]?.tick, "engraved anew");

    // Closed while the first line of the second page is the upper one, over the blank foot of a first page cut short, and the cursor elsewhere: that page is shown.
    await page.evaluate((given) => {
        const short = new DOMParser().parseFromString(given.pages[0], "image/svg+xml");
        [...short.querySelectorAll("g.system")].slice(2).forEach((system) => system.remove());
        window.motiff.show({ ...given, pages: [short.documentElement.outerHTML, ...given.pages.slice(1)] });
    }, { pages, timemap });
    await open(starts[starts.length / pages.length]);
    await page.evaluate((tick) => { window.motiff.playing({ tick, playing: false }); }, starts[0]);
    await page.evaluate(() => window.motiff.pageView({ turning: "pages", size: "width", ahead: false }));
    await resized(room.height);
    const first = await page.evaluate(() => window.motiff.inView().first);
    if (first !== 2) fault(`closed on the second page, page ${first} is shown`);
    return faults;
}

/** What is not as said above; `open` opens the score's page in a page of the browser's. */
export async function fallSheetFaults(browser, open) {
    const found = await Promise.all(Object.keys(ROOMS).map(async (shape) => {
        const page = await browser.newPage({ viewport: ROOMS[shape], hasTouch: true });
        await open(page);
        const faults = await faultsIn(page, shape);
        await page.close();
        return faults;
    }));
    return found.flat();
}
