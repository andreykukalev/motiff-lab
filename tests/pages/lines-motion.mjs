// The notes on their way to other lines («Тактов в строке», labels over them, the notes engraved again; behavior.md, part 10,
// «Что куда движется»; #1500): the first frame is what was seen, the last what is there; the line with the cursor or the place
// keeps its height and is seen whole in every frame between; what changed its line is gone by 35 % of the way and comes from
// 60 %. The motion is stopped where it is looked at, so no speed of the machine matters. Run by run.mjs.
import { readFileSync } from "node:fs";
import { laid, SHEETS } from "./new-lines.mjs";

const ROOMS = [
    { width: 834, height: 990, views: [{ turning: "pages", size: "width" }, { turning: "pages", size: "page" }, { turning: "scroll", size: "page" }] },
    { width: 1194, height: 790, views: [{ turning: "pages", size: "two" }] },
];
/** Moments of the way that are looked at, as shares of its time. */
const MOMENTS = [0.05, 0.12, 0.2, 0.28, 0.32, 0.36, 0.4, 0.44, 0.5, 0.65, 0.9];
/** So many pixels of a frame may differ: the edge of a line that reaches into the next one's paper. */
const STRAY = 600;
/** Turned back halfway the line worked on is drawn from its other picture, where the two staves stand a little closer; notes that jumped differ in ten times as many. */
const STRAY_TURNED = 12_000;

/** The notes `shown` at `view`, the cursor in the second bar of line `line`, or a place chosen there too, or (`away`) neither in view. */
const stands = (page, shown, view, line, { place = false, away = false } = {}) => page.evaluate(async ({ shown, view, line, place, away }) => {
    const { motiff } = window;
    motiff.pageView(view);
    motiff.show(shown);
    motiff.arriveLines();
    const bar = motiff.frames().filter((each) => each.line === line)[1];
    motiff.select(place ? { start: bar.tick, end: bar.tick + 720 } : null);
    motiff.playheads({ selection: null, loop: false, lead: null, words: null });
    motiff.playing({ tick: bar.tick + 120, playing: false });
    motiff.returnToPlayhead();
    if (away) motiff.playing({ tick: motiff.frames().at(-1).tick, playing: false });
    // The page's own way to the cursor over.
    document.getAnimations().forEach((motion) => motion.finish());
    await new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
    window.looked = { tick: bar.tick };
}, { shown, view, line, place, away });

/** Other pages come and arrive as the app has them; the motion stands at its beginning. Answers how long it takes, null for none. */
const leaves = (page, other) => page.evaluate((other) => {
    const { motiff } = window;
    const top = () => motiff.frames().find((bar) => bar.tick === window.looked.tick).staffTop - window.scrollY;
    const from = top(), place = motiff.placeAt({ y: window.scrollY });
    motiff.show({ ...other, moves: true });
    const arrived = motiff.arriveLines(place);
    const motions = document.getAnimations();
    motions.forEach((motion) => motion.pause());
    return { arrived, by: top() - from, lasts: motions[0]?.effect.getTiming().duration ?? null };
}, other);

export const goesTo = (page, share) => page.evaluate((share) => document.getAnimations().forEach((motion) => { motion.currentTime = motion.effect.getTiming().duration * share; }), share);
/** Two frames of the page's: what ended or was scrolled is told in the first of them, however late a busy machine draws it. */
export const frames = (page) => page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done))));
export const ends = async (page) => {
    await page.evaluate(() => { document.getAnimations().forEach((motion) => motion.finish()); return new Promise((done) => setTimeout(done, 60)); });
    await frames(page);
};

/** What of the way is wrong at one moment: `way` is how far it is, the pieces are the pictures of the bars both layouts have. */
const seenAt = (page) => page.evaluate(() => {
    const moving = document.getElementById("moving");
    if (moving === null) return { gone: true };
    const opacity = (element) => Number(getComputedStyle(element).opacity);
    const pieces = [...moving.querySelectorAll(":scope > .piece")];
    const [now, was] = pieces.slice(-2);
    const cursor = moving.querySelector(":scope > .ph-black")?.getBoundingClientRect();
    const box = was?.getBoundingClientRect();
    return {
        way: document.getAnimations()[0].effect.getComputedTiming().progress,
        kept: was === undefined ? 0 : Math.max(opacity(was), opacity(now)), top: box?.top, bottom: box?.bottom,
        old: opacity(moving.querySelector(":scope > .old")), paper: opacity(moving.querySelector(":scope > .whole")),
        cursor: cursor === undefined ? null : { x: cursor.left, top: cursor.top },
        notes: was?.querySelectorAll("g.note").length ?? 0,
    };
});

/** How many pixels two pictures of the screen differ in; read by `paper`, a page of its own. */
export const differ = (paper, one, other) => paper.evaluate(async (shots) => {
    const read = async (shot) => {
        const picture = await createImageBitmap(await (await fetch(`data:image/png;base64,${shot}`)).blob());
        const canvas = new OffscreenCanvas(picture.width, picture.height).getContext("2d");
        canvas.drawImage(picture, 0, 0);
        return canvas.getImageData(0, 0, picture.width, picture.height).data;
    };
    const [a, b] = await Promise.all(shots.map(read));
    let count = 0;
    for (let at = 0; at < a.length; at += 4) if (Math.abs(a[at] - b[at]) + Math.abs(a[at + 1] - b[at + 1]) + Math.abs(a[at + 2] - b[at + 2]) > 180) count++;
    return count;
}, [one.toString("base64"), other.toString("base64")]);

/** The whole way from `before`, looked at from its first frame to its last. `holds`: the line keeps its height. */
async function wayFaults(page, paper, before, { lasts, by }, { ms, holds, stray = STRAY }) {
    const faults = [];
    if (lasts !== ms) return [`the way takes ${lasts} ms, not ${ms}`];
    if (holds && Math.abs(by) > 1) faults.push(`the line moved ${by} px down the screen`);
    const start = await differ(paper, before, await page.screenshot());
    if (start > stray) faults.push(`the first frame differs from what was seen in ${start} pixels`);
    for (const share of MOMENTS) {
        await goesTo(page, share);
        const { gone, way, kept, old, paper: over, notes } = await seenAt(page);
        const at = `at ${Math.round((way ?? 0) * 100)} % of the way`;
        if (gone) { faults.push(`${at} nothing moves`); break; }
        if (kept < 0.99 || notes === 0) faults.push(`${at} the line worked on is ${kept} there, with ${notes} notes`);
        if (way >= 0.35 && old > 0) faults.push(`${at} the old lines are still ${old} there`);
        if (way <= 0.6 && over < 1) faults.push(`${at} the new lines come already`);
    }
    await goesTo(page, 0.9999);
    const last = await page.screenshot();
    await ends(page);
    if (!(await seenAt(page)).gone) faults.push("the pictures stay over the notes");
    const end = await differ(paper, last, await page.screenshot());
    if (end > STRAY) faults.push(`the last frame differs from the notes in ${end} pixels`);
    return faults;
}

/** From one number of bars in a line to another, and back. */
async function linesFaults(page, paper, room, view, usual, few) {
    const faults = [];
    for (const [says, shown, other, line, more] of [
        ["fewer bars, the cursor", usual, few, 2, {}], ["more bars, a place", few, usual, 5, { place: true }], ["fewer bars, neither in view", usual, few, 2, { away: true }],
    ]) {
        await stands(page, shown, view, line, more);
        const before = await page.screenshot();
        const left = await leaves(page, other);
        // A page whole in the room stands as it does: its line goes to its place there.
        const holds = view.size !== "page" && view.size !== "two" || view.turning === "scroll";
        faults.push(...(await wayFaults(page, paper, before, left, { ms: 500, holds: holds && !more.away })).map((fault) => `${room.width} wide, ${view.turning} ${view.size}, ${says}: ${fault}`));
    }
    return faults;
}

/** The same lines with other room between them take the panels' time, and notes that stand as they stood do not move at all; another note in their place comes over the one before (a try put in the piece, #1148). */
async function sameLinesFaults(page, paper, usual, closer) {
    const faults = [];
    await stands(page, usual, { turning: "pages", size: "width" }, 3);
    const before = await page.screenshot();
    faults.push(...await wayFaults(page, paper, before, await leaves(page, closer), { ms: 360, holds: true }));
    await stands(page, usual, { turning: "pages", size: "width" }, 3);
    const still = await leaves(page, usual);
    if (still.lasts !== null) faults.push(`the same notes move, for ${still.lasts} ms`);
    const lower = await page.evaluate(({ pages, timemap }) => ({ timemap, pages: pages.map((page) => {
        const drawn = new DOMParser().parseFromString(page, "image/svg+xml");
        const head = drawn.querySelectorAll("g.measure")[14]?.querySelector("g.notehead use");
        head?.setAttribute("transform", head.getAttribute("transform").replace(/, (\d+)/u, (_, y) => `, ${Number(y) + 90}`));
        return new XMLSerializer().serializeToString(drawn);
    }) }), usual);
    await stands(page, usual, { turning: "pages", size: "width" }, 3);
    const written = await page.screenshot();
    faults.push(...(await wayFaults(page, paper, written, await leaves(page, lower), { ms: 360, holds: true })).map((fault) => `another note in one's place: ${fault}`));
    return faults.map((fault) => `the same lines: ${fault}`);
}

/** Another choice halfway goes on from what is seen; a finger, a scroll and «Уменьшение движения» show the notes as they stand. */
async function onTheWayFaults(page, paper, usual, few) {
    const faults = [];
    const view = { turning: "pages", size: "width" };
    for (const share of [0.15, 0.34, 0.6]) {
        await stands(page, usual, view, 3);
        await leaves(page, few);
        await goesTo(page, share);
        const half = await page.screenshot();
        faults.push(...(await wayFaults(page, paper, half, await leaves(page, usual), { ms: 500, holds: true, stray: STRAY_TURNED })).map((fault) => `turned back after ${share}: ${fault}`));
    }
    for (const [says, ending] of [["a finger", () => window.dispatchEvent(new PointerEvent("pointerdown"))], ["a scroll", () => window.scrollBy({ top: 40, behavior: "instant" })]]) {
        await stands(page, usual, view, 3);
        await leaves(page, few);
        await goesTo(page, 0.3);
        await page.evaluate(ending);
        await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done))));
        if (!(await seenAt(page)).gone) faults.push(`${says} leaves the pictures over the notes`);
    }
    await page.emulateMedia({ reducedMotion: "reduce" });
    await stands(page, usual, view, 3);
    const { lasts, by } = await leaves(page, few);
    if (lasts !== null || !(await seenAt(page)).gone || Math.abs(by) > 1) faults.push(`with less motion it takes ${lasts} ms and the line moves ${by}`);
    await page.emulateMedia({ reducedMotion: null });
    return faults;
}

/** While the notes wait for their marks they stay where the musician brings them, seen there at once; and marks told late lose the motion only, not the line worked on. */
async function waitFaults(page, usual, few) {
    const faults = [];
    const waits = (shown, does, ms) => page.evaluate(async ({ shown, does, ms }) => {
        const { motiff } = window;
        const frames = () => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
        const at = () => ({ x: window.scrollX, y: window.scrollY });
        const cursor = () => motiff.frames().find((bar) => bar.tick === window.looked.tick).staffTop - window.scrollY;
        const place = motiff.placeAt({ y: window.scrollY }), height = cursor();
        motiff.show({ ...shown, moves: true });
        const came = at();
        if (does === "turn") { motiff.turn({ by: 1 }); motiff.turn({ by: 1 }); }
        if (does === "scroll") window.scrollBy({ top: window.scrollY > 60 ? -60 : 60, behavior: "instant" });
        if (does === "place") motiff.reveal({ start: motiff.frames().at(-3).tick });
        await frames();
        await new Promise((done) => setTimeout(done, ms));
        // Over the notes is only the way there (page-travel.ts), and nothing once it is over.
        document.getAnimations().forEach((motion) => motion.finish());
        await frames();
        const brought = at(), covered = document.getElementById("moving") !== null;
        const arrived = motiff.arriveLines(place), stands = at(), lasts = document.getAnimations().length;
        return { came, brought, covered, arrived, stands, lasts, by: cursor() - height };
    }, { shown, does, ms });
    for (const does of ["turn", "scroll", "place"]) {
        await stands(page, usual, { turning: "pages", size: "width" }, 2);
        const { came, brought, covered, arrived, stands: at } = await waits(usual, does, 0);
        if (came.x === brought.x && came.y === brought.y) faults.push(`a ${does} meanwhile moves nothing`);
        if (covered) faults.push(`a ${does} meanwhile is not seen`);
        if (!arrived || at.x !== brought.x || at.y !== brought.y) faults.push(`a ${does} meanwhile is undone: ${JSON.stringify(brought)} became ${JSON.stringify(at)}`);
    }
    for (const [says, shown, other, line, scrolls] of [["another room", usual, few, 4, false], ["another room", few, usual, 4, false], ["a scroll before another room", usual, usual, 2, true]]) {
        const room = page.viewportSize();
        await stands(page, shown, { turning: "pages", size: "width" }, line);
        const brought = await page.evaluate(async ({ other, scrolls }) => {
            window.motiff.show({ ...other, moves: true });
            if (scrolls) window.scrollBy({ top: window.scrollY > 60 ? -60 : 60, behavior: "instant" });
            await new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done)));
            return window.motiff.inView().first;
        }, { other, scrolls });
        await page.setViewportSize({ ...room, height: room.height + 70 });
        await page.evaluate(() => new Promise((done) => setTimeout(done, 100)));
        const { page: at, seen, moves } = await page.evaluate(() => {
            window.motiff.arriveLines({});
            const bar = window.motiff.frames().find((each) => each.tick === window.looked.tick);
            const box = document.querySelector("body > .ph-black").getBoundingClientRect();
            return { page: window.motiff.inView().first, seen: bar !== undefined && box.right > 0 && box.left < window.innerWidth && box.bottom > 0 && box.top < window.innerHeight, moves: document.getElementById("moving") !== null };
        });
        if (scrolls ? at !== brought || moves : !seen) faults.push(`${says} meanwhile: page ${at}, the line worked on ${seen ? "is" : "is not"} in view`);
        await page.setViewportSize(room);
        await ends(page);
    }
    await stands(page, usual, { turning: "scroll", size: "page" }, 4);
    const late = await waits(few, "nothing", 2200);
    if (!late.arrived || late.covered || late.lasts > 0 || Math.abs(late.by) > 1) faults.push(`told late the line worked on is ${late.by} px off, ${JSON.stringify(late)}`);
    return faults.map((fault) => `waiting: ${fault}`);
}

/** A line worked on that began over the view's top stands whole in the view on smaller lines. */
async function topFaults(page, usual, few) {
    const faults = [];
    for (const view of [{ turning: "pages", size: "width" }, { turning: "scroll", size: "page" }]) {
        await stands(page, few, view, 4);
        const { top, bottom } = await page.evaluate(async (other) => {
            const { motiff } = window;
            const line = () => { const bar = motiff.frames().find((each) => each.tick === window.looked.tick); return { top: bar.staffTop - window.scrollY, bottom: bar.staffBottom - window.scrollY }; };
            const stood = line();
            window.scrollBy({ top: stood.top + (stood.bottom - stood.top) * 0.6, behavior: "instant" });
            motiff.show({ ...other, moves: true });
            motiff.arriveLines({});
            return line();
        }, usual);
        await ends(page);
        if (top < 0 || bottom > page.viewportSize().height) faults.push(`${view.turning}: the line that began over the top stands from ${top} to ${bottom}`);
    }
    return faults;
}

/** The cursor goes on with the sound while the lines move, and stands on the page's own as they arrive. */
async function soundFaults(page, usual, few) {
    await stands(page, usual, { turning: "pages", size: "width" }, 3);
    await leaves(page, few);
    const frame = () => page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(done))));
    const places = [];
    for (const ticks of [120, 240, 360]) {
        await goesTo(page, 0.3);
        await page.evaluate((ticks) => window.motiff.playing({ tick: window.looked.tick + ticks, playing: true }), ticks);
        await frame();
        places.push((await seenAt(page)).cursor?.x ?? NaN);
    }
    const faults = places[0] < places[1] && places[1] < places[2] ? [] : [`the cursor stands at ${places.join(", ")} while the sound goes on`];
    await goesTo(page, 0.9999);
    await frame();
    const { cursor } = await seenAt(page);
    const own = await page.evaluate(() => document.querySelector("body > .ph-black").getBoundingClientRect().left);
    if (Math.abs(cursor.x - own) > 1) faults.push(`the cursor arrives at ${cursor.x}, not ${own}`);
    await ends(page);
    return faults;
}

/** Labels over the notes, on the page whose systems move apart for them: the line with the cursor stays, and it moves only once the page has all its marks. */
async function labelFaults(page, paper) {
    await page.setViewportSize({ width: 375, height: 420 });
    // The new words are there from the first frame: it is the notes under them that are compared.
    await page.addStyleTag({ content: ".label-sign { opacity: 0; }" });
    const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));
    const faults = [];
    const labels = () => page.evaluate(() => {
        const from = window.motiff.frames().find((bar) => bar.tick === window.looked.tick).staffTop - window.scrollY;
        window.motiff.labelMarks({ labels: [0, 3840, 7680].map((onset) => ({ onset, end: onset + 720, text: "перелёт левой", label: "Метка" })) });
        const motions = document.getAnimations();
        motions.forEach((motion) => motion.pause());
        return { by: window.motiff.frames().find((bar) => bar.tick === window.looked.tick).staffTop - window.scrollY - from, lasts: motions[0]?.effect.getTiming().duration ?? null };
    });
    await stands(page, fixture, { turning: "pages", size: "width" }, 3);
    const before = await page.screenshot();
    faults.push(...await wayFaults(page, paper, before, await labels(), { ms: 360, holds: true }));
    await page.evaluate((shown) => { window.motiff.labelMarks({ labels: [] }); window.motiff.show(shown); }, fixture);
    const opening = await labels();
    if (opening.lasts !== null) faults.push(`as the page opens its marks move the lines for ${opening.lasts} ms`);
    return faults.map((fault) => `labels: ${fault}`);
}

/** What is wrong on the way; `open` opens the score's page in a page of the browser's. */
export async function lineMotionFaults(browser, open) {
    const faults = [];
    const [usual, few, closer, paper] = await Promise.all([laid(SHEETS.usual), laid(SHEETS.few), laid(SHEETS.usual, { spacingSystem: 12 }), browser.newPage()]);
    for (const { views, ...room } of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        await page.evaluate(() => { window.webkit = { messageHandlers: { score: { postMessage: () => {} } } }; });
        for (const view of views) {
            faults.push(...await linesFaults(page, paper, room, view, usual, few));
        }
        if (room.height > room.width) {
            faults.push(...await sameLinesFaults(page, paper, usual, closer), ...await onTheWayFaults(page, paper, usual, few), ...await soundFaults(page, usual, few), ...await waitFaults(page, usual, few), ...await topFaults(page, usual, few));
        }
        await page.close();
    }
    // On a page of its own: labels over a piece just opened, nothing laid out for them before.
    const page = await browser.newPage({ hasTouch: true });
    await open(page);
    await page.evaluate(() => { window.webkit = { messageHandlers: { score: { postMessage: () => {} } } }; });
    faults.push(...await labelFaults(page, paper));
    await page.close();
    await paper.close();
    return faults;
}
