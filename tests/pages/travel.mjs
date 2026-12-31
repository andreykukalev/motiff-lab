// The sheet on its way to another place of the same notes (a page turned, half a page ahead, a place gone to), the notes in
// another view («Вид страницы»), and the iPad turned (behavior.md, part 10, «Движение», «Где ещё меняется вид нот»; #1500): the first
// frame is what was seen, the last what is there, nothing jumps as another touch comes on the way, and the notes themselves are there
// at once. The motion is stopped where it is looked at, so no speed of the machine matters. Run by run.mjs.
import { laid, SHEETS } from "./new-lines.mjs";
import { differ, ends, frames, goesTo } from "./lines-motion.mjs";

/** So many pixels of a frame may differ: the seam of the half page, which does not travel. */
const STRAY = 1_200;
/** Pages at another size are drawn from their new picture, whose edges fall elsewhere, the cursor's line as thick as the page. */
const STRAY_SIZED = 25_000;
const PAGE = { turning: "pages", size: "page" }, WIDTH = { turning: "pages", size: "width" }, SCROLL = { turning: "scroll", size: "page" };

/** The notes at a view, with nothing on its way; `turned` is the room the iPad is turned to in the same script (`turnedAtOnceFaults`). */
async function stands(page, view, line = 0, turned = null) {
    await page.evaluate(({ view, line, turned }) => {
        const { motiff } = window;
        motiff.pageView(view);
        motiff.select(null);
        motiff.playheads({ selection: null, loop: false, lead: null, words: null });
        const bar = motiff.frames().find((each) => each.line === line);
        motiff.playing({ tick: bar.tick, playing: false });
        motiff.showTick({ tick: bar.tick, instant: true });
        motiff.returnToPlayhead();
        if (turned !== null) Object.assign(window.frameElement.style, turned);
    }, { view, line, turned });
    await ends(page);
}

/** `does` in the page, its motion stopped at its beginning; answers how long it takes, null for none, and where the view is by then. */
function begun(page, does, given) {
    return page.evaluate(({ does, given }) => {
        const answer = (0, eval)(`(${does})`)(given);
        const motions = document.getAnimations().filter((motion) => !motion.effect.target.matches(".gone-to"));
        document.getAnimations().forEach((motion) => motion.pause());
        const of = (motion) => motion.effect.getTiming().duration;
        return { answer, lasts: motions.length === 0 ? null : Math.max(...motions.map(of)), x: window.scrollX, y: window.scrollY, bands: [...document.querySelectorAll("#moving > .band")].map((band) => { const box = band.getBoundingClientRect(); return [Math.round(box.top), Math.round(box.bottom)]; }) };
    }, { does: String(does), given });
}

const turn = (by) => window.motiff.turn({ by });

/** From what was seen to what is there: the first frame, the time, the last frame, and that nothing is left over the notes. */
async function wayFaults(page, paper, says, does, given, stray = STRAY) {
    const before = await page.screenshot();
    const { lasts, x, y, bands } = await begun(page, does, given);
    const faults = lasts === 360 ? [] : [`it takes ${lasts} ms, not 360`];
    const start = await differ(paper, before, await page.screenshot());
    if (start > stray) faults.push(`the first frame differs from what was seen in ${start} pixels`);
    await goesTo(page, 0.9999);
    const last = await page.screenshot();
    await ends(page);
    const end = await differ(paper, last, await page.screenshot());
    if (end > STRAY) faults.push(`the last frame differs from the notes in ${end} pixels`);
    if (await page.evaluate(() => document.getElementById("moving") !== null)) faults.push("the pictures stay over the notes");
    return { faults: faults.map((fault) => `${says}: ${fault}`), x, y, bands };
}

/** Turned again halfway, on and back: no frame jumps, and the notes are where they are to be at once. */
async function againFaults(page, paper, view) {
    const faults = [];
    for (const [says, by] of [["on", 1], ["back", -1]]) {
        await stands(page, view);
        await begun(page, turn, 1);
        await goesTo(page, 0.4);
        const half = await page.screenshot();
        const way = await wayFaults(page, paper, `turned ${says} halfway`, turn, by);
        faults.push(...way.faults);
        if (by === -1 && (way.x !== 0 || way.y !== 0)) faults.push(`turned back halfway the notes stand at ${way.x}, ${way.y}`);
        if ((await differ(paper, half, await page.screenshot())) < STRAY) faults.push(`turned ${says} halfway: nothing went anywhere`);
    }
    return faults;
}

/** Half a page ahead changes the top half alone, the next touch the rest under the seam; and both at once where the second comes on the way. */
async function halfFaults(page, paper) {
    const view = { ...PAGE, ahead: true };
    await stands(page, view);
    const half = await wayFaults(page, paper, "half a page", turn, 1);
    const rest = await wayFaults(page, paper, "the rest of the page", turn, 1);
    const height = page.viewportSize().height;
    const faults = [...half.faults, ...rest.faults];
    const seam = half.bands[0]?.[1];
    if (JSON.stringify([half.bands, rest.bands]) !== JSON.stringify([[[0, seam]], [[seam, height]]]) || !(seam > 0 && seam < height)) {
        faults.push(`half a page: what goes is ${JSON.stringify([half.bands, rest.bands])}`);
    }
    await stands(page, view);
    await begun(page, turn, 1);
    await goesTo(page, 0.4);
    const both = await wayFaults(page, paper, "the rest while the half comes", turn, 1);
    faults.push(...both.faults);
    if (both.bands.length !== 2) faults.push(`the rest while the half comes: ${both.bands.length} parts go`);
    await stands(page, view);
    await begun(page, turn, 1);
    await goesTo(page, 0.4);
    faults.push(...(await wayFaults(page, paper, "a place far on while the half comes", (line) => window.motiff.showPage({ page: line }), 3)).faults);
    return faults;
}

/** A place gone to: the sheet travels, the place is marked for a moment, and what is in view already moves nothing. */
async function placeFaults(page, paper, view) {
    const faults = [];
    const reveal = (line) => window.motiff.reveal({ start: window.motiff.frames().filter((bar) => bar.line === line)[1].tick });
    for (const [says, line] of [["near", 6], ["far on", 14], ["far back", 1]]) {
        await page.evaluate(() => { window.marked = () => document.querySelectorAll(".gone-to").length; });
        const { faults: found } = await wayFaults(page, paper, `a place ${says}`, reveal, line);
        faults.push(...found);
    }
    await stands(page, view);
    const { lasts } = await begun(page, reveal, 0);
    if (lasts !== null || (await page.evaluate(() => window.marked())) !== 0) faults.push(`a place in view moves for ${lasts} ms, or is marked`);
    await page.evaluate(reveal, 14);
    if ((await page.evaluate(() => window.marked())) !== 1) faults.push("the place gone to is not marked");
    // Its own end, not the clock's: a busy machine begins it late.
    const marks = await page.evaluate(async () => {
        const fades = document.getAnimations().find((motion) => motion.effect.target.matches("body > .gone-to"));
        await fades?.finished;
        return fades?.effect.getComputedTiming().endTime;
    });
    if (marks > 1000) faults.push(`the place gone to is marked for ${marks} ms`);
    await frames(page);
    if ((await page.evaluate(() => window.marked())) !== 0) faults.push("the place gone to stays marked");
    return faults.map((fault) => `${view.turning} ${view.size}: ${fault}`);
}

/** Pages to «Лентой» and back, one size to another: the line with the cursor stands where it stood, one view over the other. */
async function viewFaults(page, paper) {
    const faults = [];
    const top = () => page.evaluate(() => document.querySelector("body > .ph-black").getBoundingClientRect().top);
    for (const [from, to, line] of [[WIDTH, SCROLL, 3], [SCROLL, WIDTH, 9], [WIDTH, PAGE, 3], [PAGE, WIDTH, 5]]) {
        await stands(page, from, line);
        const stood = await top();
        const { faults: found } = await wayFaults(page, paper, `${from.turning} ${from.size} to ${to.turning} ${to.size}`, (view) => { window.motiff.pageView(view); }, to, from.turning === to.turning ? STRAY_SIZED : STRAY);
        const now = await top();
        faults.push(...found);
        // A page whole in the room stands as it does.
        if (to.size !== "page" || to.turning === "scroll") {
            if (Math.abs(now - stood) > 2) faults.push(`${from.turning} to ${to.turning} ${to.size}: the line with the cursor went from ${stood} to ${now}`);
        }
    }
    return faults;
}

/** The iPad turned: the line with the cursor stays in the view, whole, and the notes come there from where it was. */
async function rotationFaults(page) {
    const faults = [];
    const room = page.viewportSize();
    for (const view of [WIDTH, PAGE, SCROLL]) {
        for (const line of [1, 4, 8]) {
            await stands(page, view, line);
            // Looked at in the frame that finds the room, once the page's own observer has laid the notes out (page-layout.ts
            // `listenResize`): what is painted first, however late a busy machine draws the next.
            await page.evaluate(() => {
                const width = window.innerWidth;
                window.turned = new Promise((done) => {
                    const watch = new ResizeObserver(() => {
                        if (window.innerWidth === width) return;
                        watch.disconnect();
                        const box = document.querySelector("body > .ph-black").getBoundingClientRect();
                        done({ moves: document.getElementById("moving") !== null, top: box.top, bottom: box.bottom, left: box.left, room: [window.innerWidth, window.innerHeight] });
                    });
                    watch.observe(document.querySelector("body > .room"));
                });
            });
            await page.setViewportSize({ width: room.height, height: room.width });
            const seen = await page.evaluate(() => window.turned);
            const says = `turned, ${view.turning} ${view.size}, line ${line}`;
            if (seen.top < 0 || seen.bottom > seen.room[1] || seen.left < 0 || seen.left > seen.room[0]) faults.push(`${says}: the cursor is at ${JSON.stringify(seen)}`);
            if (!seen.moves) faults.push(`${says}: nothing moves`);
            await page.setViewportSize(room);
            // The notes are laid out in this room again before the next turn.
            await page.waitForFunction((width) => window.innerWidth === width, room.width);
            await frames(page);
            await ends(page);
        }
    }
    return faults;
}

/**
 * The notes at another place and the iPad turned before a frame is drawn between them: they come to stand as they do with one drawn.
 * The page stands in a frame of the test's, whose size changes in the very script that shows the place.
 */
async function turnedAtOnceFaults(outer, comes) {
    await outer.setViewportSize({ width: 1000, height: 1000 });
    await outer.evaluate(() => new Promise((done) => {
        const pad = document.body.appendChild(document.createElement("iframe"));
        pad.style.cssText = "position: fixed; top: 0; left: 0; border: 0; width: 834px; height: 990px";
        pad.onload = done;
        pad.src = location.href;
    }));
    const page = outer.frames().find((each) => each !== outer.mainFrame());
    await page.waitForFunction(() => window.motiff?.show !== undefined);
    await comes(page);
    const upright = { width: "834px", height: "990px" }, across = { width: "990px", height: "834px" };
    const faults = [];
    for (const view of [WIDTH, SCROLL]) {
        const tops = [];
        for (const drawn of [true, false]) {
            await stands(page, view, 0, upright);
            await stands(page, view, 4);
            if (drawn) await stands(page, view, 1);
            await stands(page, view, 1, across);
            tops.push(await page.evaluate(() => Math.round(document.querySelector("body > .ph-black").getBoundingClientRect().top)));
        }
        if (tops[0] !== tops[1]) faults.push(`turned at once, ${view.turning} ${view.size}: the cursor is at ${tops[1]}, not ${tops[0]}`);
    }
    return faults;
}

/** While the sheet goes the cursor goes on with the sound; «Уменьшение движения» shows the notes there at once. */
async function soundFaults(page) {
    const faults = [];
    await stands(page, SCROLL, 2);
    await begun(page, () => window.motiff.reveal({ start: window.motiff.frames().find((bar) => bar.line === 6).tick }));
    const cursorAt = async (ticks) => {
        await page.evaluate((ticks) => window.motiff.playing({ tick: window.motiff.frames().find((bar) => bar.line === 2).tick + ticks, playing: true, auto: false }), ticks);
        await frames(page);
        return page.evaluate(() => document.querySelector("#moving .sheet > .ph-black")?.getBoundingClientRect().left ?? NaN);
    };
    const [one, other] = [await cursorAt(120), await cursorAt(600)];
    if (!(one < other)) faults.push(`the cursor stands at ${one}, ${other} while the sound goes on`);
    await ends(page);
    await page.emulateMedia({ reducedMotion: "reduce" });
    await stands(page, PAGE);
    const { lasts, x } = await begun(page, turn, 1);
    if (lasts !== null || x === 0) faults.push(`with less motion the page takes ${lasts} ms and stands at ${x}`);
    await page.emulateMedia({ reducedMotion: null });
    return faults;
}

/** The motion not stopped: a second touch gets its whole time though the first motion would end before, a scroll is seen at once, and the second of two places gone to is marked. */
async function clockFaults(page) {
    const faults = [];
    const passes = (does) => page.evaluate(async (does) => {
        const frame = () => new Promise((done) => requestAnimationFrame(done));
        const covered = () => document.getElementById("moving") !== null, marked = () => document.querySelectorAll("body > .gone-to").length;
        const bar = (line) => ({ start: window.motiff.frames().find((each) => each.line === line).tick });
        if (does === "half") {
            window.motiff.turn({ by: 1 });
            const [first] = document.getAnimations();
            first.currentTime = 120;
            window.motiff.turn({ by: 1 });
            const newest = document.getAnimations().find((motion) => motion !== first);
            newest.pause();
            await first.finished;
            await frame();
            await frame();
            return covered();
        }
        if (does === "scroll") {
            window.motiff.reveal(bar(8));
            document.getAnimations().forEach((motion) => motion.pause());
            await frame();
            await frame();
            const before = covered();
            window.scrollBy({ top: 40, behavior: "instant" });
            // Gone by the first frame that shows the scroll, before it is painted.
            await frame();
            return before && !covered();
        }
        window.motiff.reveal(bar(8));
        const [old] = document.getAnimations().filter((motion) => motion.effect.target.matches(".gone-to"));
        window.motiff.reveal(bar(1));
        // The new mark stays however late the frames come; the old one ends, if it was not taken back with its mark.
        document.getAnimations().filter((motion) => motion !== old).forEach((motion) => motion.pause());
        if (old.playState !== "idle") old.finish();
        await frame();
        await frame();
        return marked() === 1;
    }, does);
    for (const [view, does, says] of [[{ ...PAGE, ahead: true }, "half", "the rest of the page ends with the half"], [SCROLL, "scroll", "a scroll is hidden by the pictures"], [SCROLL, "marks", "the second place gone to is not marked"]]) {
        await stands(page, view);
        if (!(await passes(does))) faults.push(says);
        await ends(page);
    }
    return faults;
}

/** What is wrong on the way; `open` opens the score's page in a page of the browser's. */
export async function travelFaults(browser, open) {
    const [notes, paper] = await Promise.all([laid(SHEETS.usual), browser.newPage()]);
    const comes = (page) => page.evaluate((notes) => { window.webkit = { messageHandlers: { score: { postMessage: () => {} } } }; window.motiff.pageView({ turning: "pages", size: "page" }); window.motiff.show(notes); window.motiff.arriveLines({}); }, notes);
    const one = async (look) => {
        const page = await browser.newPage({ viewport: { width: 834, height: 990 }, hasTouch: true });
        await open(page);
        await comes(page);
        const faults = await look(page, comes);
        await page.close();
        return faults;
    };
    const found = await Promise.all([
        (page) => againFaults(page, paper, PAGE), (page) => halfFaults(page, paper), (page) => placeFaults(page, paper, SCROLL), (page) => placeFaults(page, paper, WIDTH),
        (page) => viewFaults(page, paper), rotationFaults, turnedAtOnceFaults, soundFaults, clockFaults,
    ].map(one));
    await paper.close();
    return found.flat();
}
