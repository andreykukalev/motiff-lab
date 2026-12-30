// The line the musician works on, the chosen place's or the cursor's, keeps its height on the screen as a panel beside the
// notes comes and goes (behavior.md, «Боковая панель»; #1351), and with neither in view the first system stays the first
// (E-paper-15): the pages' scale follows the notes' room, and a page made smaller ends sooner and begins lower, so only a
// browser's own layout can show it. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/**
 * The notes' room on an 11-inch iPad with a panel open beside them and with it gone (`size.panel-width`,
 * `size.panel-width-narrow`), and one that only its height changes (the falling notes under them).
 */
const ROOMS = {
    landscape: { open: { width: 1194 - 376, height: 662 }, gone: { width: 1194, height: 662 } },
    portrait: { open: { width: 834 - 320, height: 990 }, gone: { width: 834, height: 990 } },
    under: { open: { width: 834, height: 430 }, gone: { width: 834, height: 990 } },
};

const VIEWS = [{ turning: "pages", size: "width" }, { turning: "scroll", size: "page" }];
/** The systems a view starts from: early on the first page, further down, and near its end. */
const SYSTEMS = [1, 3, 4];
const PAGES = 4;

/** The fixture's one page as `PAGES` pages of a piece, one after another in time, each with ids of its own. */
export function piece() {
    const [svg] = fixture.pages;
    const held = fixture.timemap.filter((entry) => entry.measureOn !== undefined && svg.includes(` id="${entry.measureOn}"`));
    const next = fixture.timemap.find((entry) => entry.measureOn !== undefined && entry.qstamp > held.at(-1).qstamp);
    const own = (index) => (id) => `${id}_${index}`;
    const pages = [];
    const timemap = [];
    for (let index = 0; index < PAGES; index++) {
        const id = own(index);
        pages.push(svg.replace(/( id="| xlink:href="#)([^"]+)"/g, (_, name, value) => `${name}${id(value)}"`));
        for (const entry of fixture.timemap.filter((each) => each.qstamp < next.qstamp)) {
            const named = Object.fromEntries(["on", "off", "restsOn", "restsOff"].filter((key) => entry[key]).map((key) => [key, entry[key].map(id)]));
            timemap.push({ ...entry, ...named, qstamp: entry.qstamp + index * next.qstamp, ...(entry.measureOn && { measureOn: id(entry.measureOn) }) });
        }
    }
    return { pages, timemap };
}

/** Where the view stands: the system its top crosses, by its first tick, and the scroll. */
const stands = (page) => page.evaluate(() => ({ key: window.motiff.placeAt({ y: window.scrollY })?.key, y: window.scrollY }));

/** The room given another size, and the page's answer to it over. */
async function resized(page, room) {
    await page.setViewportSize(room);
    await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))));
}

/**
 * Upright a page whole beside the panel is not scrolled there: gone back to its room, the notes stand as they stood
 * ("Лентой" the first line went, E-paper-15).
 */
async function returnFaults(page, { open, gone }) {
    const faults = [];
    await page.evaluate(() => window.motiff.showPage({ page: 1, instant: true }));
    for (const top of [40, 90, 130]) {
        await resized(page, gone);
        await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), top);
        await resized(page, gone);
        const before = await stands(page);
        await resized(page, open);
        await resized(page, gone);
        const back = await stands(page);
        if (before.y < top || Math.abs(back.y - before.y) > 1) faults.push(`scrolled to ${top}, the panel opened and closed: at ${back.y}`);
    }
    return faults;
}

/** What went wrong from one place in the notes, as the panel goes and comes back. */
async function faultsFrom(page, system, { open, gone }) {
    await resized(page, open);
    const line = await page.evaluate((line) => window.motiff.wholeLine({ line }), system);
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), line.top);
    await resized(page, open);
    const before = await stands(page);
    if (before.y <= 0) {
        return ["the notes did not scroll, so nothing was checked"];
    }
    await resized(page, gone);
    const alone = await stands(page);
    await resized(page, open);
    const back = await stands(page);
    return [
        ...(alone.key === before.key ? [] : [`the view began at ${before.key}, the panel gone: at ${alone.key}`]),
        ...(back.key === before.key && Math.abs(back.y - before.y) <= 1 ? [] : [`the view stood at ${before.key} (${before.y}), the panel back: at ${back.key} (${back.y})`]),
    ];
}

/**
 * The room held under a page that ends too soon goes as a page is turned, though marks were drawn while it was held: else
 * every later page would scroll into blank paper.
 */
async function heldFaults(page, { open, gone }) {
    const reach = () => page.evaluate(() => document.documentElement.scrollHeight);
    await resized(page, gone);
    await page.evaluate(() => window.motiff.turn({ by: 1 }));
    const own = await reach();
    await page.evaluate(() => window.motiff.showPage({ page: 1 }));
    await resized(page, open);
    const line = await page.evaluate((line) => window.motiff.wholeLine({ line }), SYSTEMS.at(-1));
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), line.top);
    await resized(page, open);
    await resized(page, gone);
    const held = await reach();
    await page.evaluate(() => window.motiff.draw({ marks: [] }));
    await page.evaluate(() => window.motiff.turn({ by: 1 }));
    const after = await reach();
    return [
        ...(held > own ? [] : ["no room was held, so nothing was checked"]),
        ...(after === own ? [] : [`the pages reach ${own}, and ${after} after the room held under one of them`]),
    ];
}

/** Where the staves of the system with the bar at `tick` are on the screen, and whether its page is in the view whole. */
const line = (page, tick) => page.evaluate((tick) => {
    const bar = window.motiff.frames().find((frame) => frame.tick === tick);
    const pages = [...document.querySelectorAll("#pages > .page")].map((element) => element.getBoundingClientRect());
    const at = pages.findIndex((box) => box.left <= bar.left - scrollX + 1 && box.right >= bar.right - scrollX - 1 && box.top <= bar.staffTop - scrollY && box.bottom >= bar.staffTop - scrollY);
    const paper = parseFloat(getComputedStyle(document.getElementById("pages")).marginTop);
    return { y: bar.staffTop - window.scrollY, paper, whole: at >= 0 && window.motiff.frames().every((frame) => {
        const own = frame.staffTop - scrollY >= pages[at].top && frame.staffTop - scrollY < pages[at].bottom && frame.left - scrollX >= pages[at].left && frame.left - scrollX < pages[at].right;
        return !own || (frame.staffTop - scrollY >= 0 && frame.bottom - scrollY <= innerHeight);
    }) };
}, tick);

/**
 * What went wrong with the line of a place, or of the cursor, on each system in view as the panel comes and goes; `told`,
 * the view told again a while "before" the room changes or "after", as the app does with a panel.
 */
async function keptFaults(page, { open, gone }, by, told = null) {
    const faults = [];
    const change = async (room) => {
        const tell = () => page.evaluate(() => window.motiff.pageView({ turning: document.body.dataset.turning, size: document.body.dataset.size }));
        if (told === "before") await tell();
        await resized(page, room);
        if (told === "after") await tell();
    };
    await resized(page, gone);
    await page.evaluate((told) => {
        window.motiff.showPage({ page: 2, instant: true });
        if (told !== null) window.scrollBy({ top: 150, behavior: "instant" });
    }, told);
    await resized(page, gone);
    const ticks = await page.evaluate(() => {
        const lines = new Map();
        for (const { line, tick, end, staffTop, bottom } of window.motiff.frames()) {
            if (!lines.has(line) && staffTop > scrollY && bottom < scrollY + innerHeight - 16) lines.set(line, tick);
        }
        const box = [...document.querySelectorAll("#pages > .page")][1].getBoundingClientRect();
        return window.motiff.frames().filter((frame) => lines.get(frame.line) === frame.tick && frame.left >= box.left + scrollX && frame.right <= box.right + scrollX + 1).map((frame) => frame.tick);
    });
    if (ticks.length < 1) {
        return ["no system in view, so nothing was checked"];
    }
    for (const tick of ticks) {
        await page.evaluate(({ tick, by }) => {
            window.motiff.select(by === "place" ? { start: tick, end: tick + 240, startLabel: "", endLabel: "" } : null);
            window.motiff.playheads({ selection: null, rests: true });
            window.motiff.playing({ tick, playing: false });
        }, { tick, by });
        const before = await line(page, tick);
        await change(open);
        const beside = await line(page, tick);
        await change(gone);
        const back = await line(page, tick);
        // A page whole in the room goes no higher than its own place.
        const lowered = beside.whole && beside.paper === 0 && beside.y > before.y;
        if (Math.abs(beside.y - before.y) > 1.5 && !lowered) faults.push(`the ${by}'s line at ${before.y.toFixed(1)} stands at ${beside.y.toFixed(1)} beside the panel`);
        if (Math.abs(back.y - before.y) > 1.5) faults.push(`the ${by}'s line at ${before.y.toFixed(1)} is back at ${back.y.toFixed(1)}`);
        if (open.height > open.width * 1.5 && !beside.whole) faults.push(`beside the panel the page of the ${by}'s line at ${before.y.toFixed(1)} is not whole`);
    }
    return faults;
}

/**
 * In a room the app does not move them to itself the notes grow by a copy over them, from the size they had, that is gone in the panel's time or as a finger
 * comes; the pages stand where they will meanwhile. None with «Уменьшение движения».
 */
async function motionFaults(page, { open, gone }) {
    const copy = () => page.evaluate(() => {
        const sheet = document.querySelector("#moving > div");
        sheet?.getAnimations()[0].pause();
        const height = (selector) => document.querySelector(selector)?.getBoundingClientRect().height;
        return { shown: sheet !== null, moving: height("#moving .page"), page: height("#pages > .page") };
    });
    const pageHeight = () => page.evaluate(() => document.querySelector("#pages > .page").getBoundingClientRect().height);
    await resized(page, gone);
    await page.waitForTimeout(400);
    const before = await pageHeight();
    const left = await page.evaluate(() => document.getElementById("moving") !== null);
    await resized(page, open);
    const way = await copy();
    await page.evaluate(() => document.body.dispatchEvent(new PointerEvent("pointerdown", { bubbles: true })));
    const pressed = await copy();
    await page.emulateMedia({ reducedMotion: "reduce" });
    await resized(page, gone);
    const still = await copy();
    await page.emulateMedia({ reducedMotion: "no-preference" });
    await resized(page, open);
    // The page beside this one, just out of sight, is not seen beside a page on its way to grow.
    await resized(page, gone);
    const grown = await page.evaluate(() => ({ pages: document.querySelectorAll("#moving .page").length, seen: [...document.querySelectorAll("#pages > .page")]
        .filter((page) => { const box = page.getBoundingClientRect(); return box.right > 0 && box.left < innerWidth && box.top < innerHeight * 2; }).length }));
    return [
        ...(grown.pages > 0 && grown.pages <= grown.seen ? [] : [`${grown.pages} pages are on their way to grow, and ${grown.seen} are there`]),
        ...(left ? ["the copy of the notes on their way stays over them"] : []),
        ...(way.shown && way.moving > way.page && way.moving <= before + 1 ? [] : [`on the way from ${before} the page is ${way.moving} high, and ${way.page} under it`]),
        ...(pressed.shown ? ["a finger on the notes finds their copy"] : []),
        ...(still.shown ? ["the notes grow with «Уменьшение движения»"] : []),
    ];
}

/**
 * Where the app moves the notes itself with the panel (Swift's PolkaFrameMotion), the page tells how the page of the line worked on came
 * from where it stood, once it stands laid out in its new room, and shows no copy of its own; also where the view is told in that
 * room, two pages side by side made one.
 */
async function carriedFaults(page, { open, gone }) {
    const faults = [];
    const box = (number) => page.evaluate((number) => {
        const { left, top, height } = document.querySelector(`#pages > .page[data-page="${number}"]`).getBoundingClientRect();
        return { left, top, height };
    }, number);
    const goes = async (room, view) => {
        const [number, before] = await page.evaluate(() => { window.motiff.leave(); return window.motiff.inView().first; }).then(async (first) => [first, await box(first)]);
        const answer = page.evaluate((more) => window.motiff.arrive({ more }), view !== undefined);
        await page.setViewportSize(room);
        let move = await answer;
        if (view !== undefined) {
            await page.evaluate((size) => window.motiff.pageView({ turning: "pages", size }), view);
            move = await page.evaluate(() => window.motiff.arrive({ more: false }));
        }
        const copy = await page.evaluate(() => document.getElementById("moving") !== null);
        const after = await box(number);
        const says = `carried to ${room.width}${view === undefined ? "" : `, then "${view}"`}`;
        if (copy) faults.push(`${says}: a copy of the page's own is over the notes`);
        const told = move && { left: before.left * move.scale + move.x, top: before.top * move.scale + move.y, height: before.height * move.scale };
        if (told === null || ["left", "top", "height"].some((side) => Math.abs(told[side] - after[side]) > 1)) {
            faults.push(`${says}: page ${number} is told at ${JSON.stringify(told)} and stands at ${JSON.stringify(after)}`);
        }
        return move;
    };
    await resized(page, gone);
    await page.evaluate(() => { window.motiff.select(null); window.motiff.pageView({ turning: "pages", size: "width" }); window.motiff.showPage({ page: 2, instant: true }); });
    const [smaller, larger] = [await goes(open), await goes(gone)];
    if (!(smaller?.scale < 1 && larger?.scale > 1)) faults.push(`the page went by ${smaller?.scale} beside the panel and by ${larger?.scale} back`);
    const stayed = await goes(gone);
    if (stayed === null || Math.abs(stayed.scale - 1) > 0.001) faults.push(`in the same room the page went by ${stayed?.scale}`);
    await page.evaluate(() => { window.motiff.pageView({ turning: "pages", size: "two" }); window.motiff.showPage({ page: 1, instant: true }); });
    await goes(open, "page");
    await goes(gone, "two");
    if ((await page.evaluate(() => window.motiff.arrive({ more: false }))) !== null) faults.push("a page that did not leave tells a way");
    return faults;
}

/**
 * Two pages side by side are one beside a panel (E-lines-14): the one with the place, its line at its height, whether the
 * page hears first of its room or of the view; and both are back as they stood.
 */
async function pairFaults(page, { open, gone }) {
    const faults = [];
    const view = (size) => page.evaluate((size) => window.motiff.pageView({ turning: "pages", size }), size);
    for (const order of ["the room", "the view"]) {
        const change = async (room, size) => {
            if (order === "the view") await view(size);
            await resized(page, room);
            if (order === "the room") await view(size);
            await resized(page, room);
        };
        await resized(page, gone);
        await view("two");
        for (const second of [false, true]) {
            const tick = await page.evaluate((second) => {
                window.motiff.showPage({ page: 2, instant: true });
                const bars = window.motiff.frames().filter((frame) => frame.left > scrollX && frame.right < scrollX + innerWidth);
                const bar = bars.filter((frame) => (frame.left - scrollX > innerWidth / 2) === second)[4];
                window.motiff.select({ start: bar.tick, end: bar.tick + 240, startLabel: "", endLabel: "" });
                return bar.tick;
            }, second);
            const at = () => page.evaluate((tick) => {
                const bar = window.motiff.frames().find((frame) => frame.tick === tick);
                return { x: bar.left - scrollX, y: bar.staffTop - scrollY, seen: bar.left >= scrollX && bar.right <= scrollX + innerWidth };
            }, tick);
            const before = await at();
            await change(open, "page");
            const beside = await at();
            await change(gone, "two");
            const back = await at();
            const says = `two pages, the place on the ${second ? "second" : "first"}, ${order} first`;
            if (!beside.seen || Math.abs(beside.y - before.y) > 1.5) faults.push(`${says}: at ${JSON.stringify(before)}, beside the panel at ${JSON.stringify(beside)}`);
            if (Math.abs(back.x - before.x) > 1.5 || Math.abs(back.y - before.y) > 1.5) faults.push(`${says}: at ${JSON.stringify(before)}, back at ${JSON.stringify(back)}`);
        }
    }
    return faults;
}

/**
 * Under clean paper over the page, a place gone to on another page, the music gone there and the next page's top half over
 * this one stand where they do without the paper.
 */
async function paperFaults(page, { open, gone }) {
    const faults = [];
    const view = (ahead, size = "width") => page.evaluate((shown) => window.motiff.pageView({ turning: "pages", ...shown }), { ahead, size });
    const ways = {
        "a place gone to": (tick) => window.motiff.reveal({ start: tick }),
        "the music": (tick) => window.motiff.playing({ tick, playing: true }),
        "the half ahead": () => { window.scrollTo({ top: document.documentElement.scrollHeight, behavior: "instant" }); window.motiff.turn({ by: 1 }); },
    };
    // A line in the middle of its page, and its last.
    for (const [says, way, at] of Object.entries(ways).flatMap((each) => [[...each, 1], [...each, -1]])) {
        const seen = [];
        for (const paper of [false, true]) {
            await resized(page, gone);
            await view(says === "the half ahead");
            const tick = await page.evaluate((at) => {
                window.motiff.playheads({ selection: null, rests: true });
                window.motiff.playing({ tick: 0, playing: false });
                window.motiff.showPage({ page: 1, instant: true });
                const lines = [...new Map(window.motiff.frames().map((frame) => [frame.line, frame])).values()];
                window.motiff.select({ start: lines[1].tick, end: lines[1].tick + 240, startLabel: "", endLabel: "" });
                return lines.filter((frame) => frame.left > lines[0].left + innerWidth / 2 && frame.left < lines[0].left + innerWidth * 1.5).at(at).tick;
            }, at);
            await resized(page, gone);
            await resized(page, open);
            // Another size and back lets the paper go.
            if (!paper) await view(false, "page");
            await view(says === "the half ahead");
            const held = await page.evaluate(() => parseFloat(getComputedStyle(document.getElementById("pages")).marginTop));
            if (paper !== held > 1) faults.push(`${says}: ${held} of paper is over the page, so nothing was checked`);
            await page.evaluate(way, tick);
            await page.waitForTimeout(500);
            // The music goes on in the same bar.
            if (says === "the music") await page.evaluate(way, tick + 60);
            await page.waitForTimeout(500);
            seen.push(await page.evaluate(({ tick, half }) => half ? document.querySelector("#ahead .page")?.getBoundingClientRect().top
                : window.motiff.frames().find((frame) => frame.tick === tick).staffTop - scrollY, { tick, half: says === "the half ahead" }));
        }
        if (!(Math.abs(seen[0] - seen[1]) <= 1.5)) faults.push(`${says} is at ${seen[0]}, and with paper over the page at ${seen[1]}`);
    }
    return faults;
}

/** The clean paper over a page made smaller goes as the notes come on other lines. */
async function otherLinesFaults(page, { open, gone }) {
    const paper = () => page.evaluate(() => document.querySelector("#pages > .page").getBoundingClientRect().top + scrollY);
    await resized(page, open);
    await page.evaluate(() => window.motiff.standAt(window.motiff.placeAt({ y: scrollY })));
    const own = await paper();
    await resized(page, gone);
    await page.evaluate(() => {
        window.motiff.showPage({ page: 1, instant: true });
        const bar = window.motiff.frames().filter((frame) => frame.bottom < innerHeight && frame.right < innerWidth).at(-1);
        window.motiff.select({ start: bar.tick, end: bar.tick + 240, startLabel: "", endLabel: "" });
    });
    await resized(page, gone);
    await resized(page, open);
    const held = await paper();
    await page.evaluate(() => window.motiff.standAt(window.motiff.placeAt({ y: scrollY })));
    const after = await paper();
    return [
        ...(held > own + 1 ? [] : ["no paper was over the page, so nothing was checked"]),
        ...(Math.abs(after - own) <= 1 ? [] : [`on other lines the page is ${after - own} lower`]),
    ];
}

/** The views whose first system changed; `open` opens the score's page in a page of the browser's. */
export async function besideFaults(browser, open) {
    const faults = [];
    const shown = piece();
    for (const [side, rooms] of Object.entries(ROOMS)) {
        for (const view of VIEWS) {
            const page = await browser.newPage({ viewport: rooms.open, hasTouch: true });
            await open(page);
            await page.evaluate(({ shown, view }) => {
                window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
                window.motiff.show(shown);
                window.motiff.pageView(view);
            }, { shown, view });
            faults.push(...(await returnFaults(page, rooms)).map((fault) => `${side}, ${view.turning}: ${fault}`));
            for (const system of side === "portrait" ? [] : SYSTEMS) {
                faults.push(...(await faultsFrom(page, system, rooms)).map((fault) => `${side}, ${view.turning}, system ${system}: ${fault}`));
            }
            if (side === "portrait") {
                faults.push(...(await motionFaults(page, rooms)).map((fault) => `${side}, ${view.turning}: ${fault}`));
            }
            for (const by of ["place", "cursor"]) {
                faults.push(...(side === "under" ? [] : await keptFaults(page, rooms, by)).map((fault) => `${side}, ${view.turning}: ${fault}`));
            }
            if (side === "portrait" && view.turning === "pages") {
                faults.push(...(await otherLinesFaults(page, rooms)).map((fault) => `${side}: ${fault}`));
            }
            for (const told of side === "under" ? [] : ["before", "after"]) {
                faults.push(...(await keptFaults(page, rooms, "place", told)).map((fault) => `${side}, ${view.turning}, the view told ${told}: ${fault}`));
            }
            if (side === "landscape" && view.turning === "pages") {
                faults.push(...(await paperFaults(page, rooms)).map((fault) => `${side}: ${fault}`));
                faults.push(...(await pairFaults(page, rooms)).map((fault) => `${side}: ${fault}`));
                faults.push(...(await carriedFaults(page, rooms)).map((fault) => `${side}: ${fault}`));
            }
            if (side === "under" && view.turning === "pages") {
                faults.push(...(await heldFaults(page, rooms)).map((fault) => `${side}, ${view.turning}: ${fault}`));
            }
            await page.close();
        }
    }
    return faults;
}
