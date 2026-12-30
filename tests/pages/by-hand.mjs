// The sheet led by the frame of the piece's map, by the shelf's arrows or by a finger (#1441, #1414; canvas NT-07, NT-08): what the page
// tells of the stretch on the screen (`sheet`), where a stretch brings it (`showStretch`), and that what plays leaves it to the hand
// until the next Play or the way back to the cursor. Run by run.mjs.
import { laid } from "./new-lines.mjs";

const VIEWS = [
    { turning: "scroll", size: "width", room: { width: 834, height: 990 } },
    { turning: "scroll", size: "width", room: { width: 1194, height: 640 } },
    { turning: "pages", size: "width", room: { width: 834, height: 600 } },
    { turning: "pages", size: "page", room: { width: 834, height: 990 } },
    { turning: "pages", size: "two", room: { width: 1194, height: 640 } },
];

/** The frame led along the whole piece: the sheet shows what the frame is over, and never the other way. */
async function ledFaults(page, turning) {
    return page.evaluate(async (turning) => {
        const { motiff } = window;
        const frame = () => new Promise((done) => requestAnimationFrame(done));
        // The sheet is told in the frame after its scroll, which a busy machine draws later than any time to wait.
        const settled = async () => {
            await new Promise((done) => setTimeout(done, 120));
            for (let drawn = 0; drawn < 3; drawn++) await frame();
        };
        const sheet = () => window.told.filter((each) => each.sheet).at(-1)?.sheet;
        const faults = [];
        await settled();
        const first = sheet();
        if (first === undefined || first.start !== 0) return [`at the start the screen shows ${JSON.stringify(first)}`];
        const beside = motiff.inView();
        if (turning === "pages" && beside.last > beside.first && first.end !== motiff.firstTickOn({ page: beside.last + 1 })) {
            faults.push(`pages ${beside.first}–${beside.last} show, told as ${first.start}…${first.end}`);
        }
        const end = Math.max(...motiff.frames().map((bar) => bar.tick)), wide = first.end - first.start;
        let before = -1;
        for (let share = 0; share <= 1; share += 0.125) {
            const start = share * Math.max(end - wide, 0);
            motiff.showStretch({ start, end: start + wide });
            await settled();
            const now = sheet(), middle = start + wide / 2;
            if (now.start < before) faults.push(`led on to ${start}, the sheet went back to ${now.start}`);
            before = now.start;
            const near = turning === "scroll" ? Math.abs(now.start - start) < 40 || now.end > end : now.start <= middle && now.end >= middle;
            if (!near) faults.push(`led to ${start}…${start + wide}, the screen shows ${now.start}…${now.end}`);
            if (now.from > now.to || now.to < now.start || now.from > now.end) faults.push(`the lines read, ${now.from}…${now.to}, are not on the screen`);
        }
        // The frame led to the piece's end, as wide as the view it came from, brings the last page, however short.
        const { count } = motiff.inView();
        motiff.showPage({ page: count });
        await settled();
        const over = sheet().end;
        motiff.showStretch({ start: 0, end: wide });
        await settled();
        motiff.showStretch({ start: over - wide, end: over });
        await settled();
        if (turning === "pages" && motiff.inView().last !== count) faults.push(`led to the end, page ${motiff.inView().last} of ${count} shows`);
        return faults;
    }, turning);
}

/** What plays from page 1 after the sheet was moved by hand to page `to`. */
async function heldFaults(page, move) {
    return page.evaluate(async (move) => {
        const { motiff } = window;
        const settled = () => new Promise((done) => setTimeout(done, 700));
        const shows = () => motiff.inView().first;
        const faults = [];
        const second = motiff.frames()[1].tick, third = motiff.frames()[2].tick;
        motiff.playheads({ loop: false, selection: null });
        motiff.playing({ tick: second, playing: true, follow: true });
        await settled();
        if (move === "page") {
            motiff.byHand();
            motiff.showPage({ page: 3 });
        } else {
            const { tick } = motiff.frames().find((bar) => bar.tick >= motiff.firstTickOn({ page: 3 }));
            motiff.showStretch({ start: tick, end: tick + 1 });
        }
        await settled();
        const brought = shows();
        if (brought < 2) faults.push(`${move}: the third page brought, page ${brought} shows`);
        motiff.playing({ tick: third, playing: true, follow: false });
        await settled();
        if (shows() !== brought) faults.push(`${move}: what plays took the view to page ${shows()}`);
        motiff.returnToPlayhead();
        await settled();
        if (shows() !== 1) faults.push(`${move}: back to the cursor page ${shows()} shows`);
        return faults;
    }, move);
}

/** A finger that scrolls while the notes play has the sheet, one that only slips has not. */
async function fingerFaults(page) {
    const cdp = await page.context().newCDPSession(page);
    const drag = async (by) => {
        await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ x: 400, y: 500 }] });
        for (let step = 1; step <= 6; step++) await cdp.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: [{ x: 400, y: 500 - by * step / 6 }] });
        await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
        await page.waitForTimeout(400);
    };
    const play = async (tick, follow) => {
        await page.evaluate(({ tick, follow }) => window.motiff.playing({ tick, playing: true, follow }), { tick, follow });
        await page.waitForTimeout(600);
        return page.evaluate(() => window.scrollY);
    };
    const second = await page.evaluate(() => window.motiff.frames()[1].tick);
    await page.evaluate(() => window.motiff.playheads({ loop: false, selection: null }));
    await play(second, true);
    await drag(300);
    // Longer than the sheet runs on after the finger, and than the pause after a touch that moved nothing.
    await page.waitForTimeout(4200);
    // Music off the screen, and not the bar that sounds already: how far the sheet ran on after the finger goes by how busy the machine is.
    const { left, far } = await page.evaluate(() => {
        const { motiff } = window;
        return { left: window.scrollY, far: motiff.inView().first > 1 ? motiff.frames()[2].tick : motiff.firstTickOn({ page: 3 }) };
    });
    const faults = [];
    if (left < 100) faults.push(`a finger's drag scrolled to ${left} alone`);
    if (Math.abs(await play(far, false) - left) > 1) faults.push("what plays took the sheet from the finger that scrolled it");
    if (Math.abs(await play(far + 1, true) - left) < 1) faults.push("the next Play did not take the sheet to the music");
    return faults;
}

/** A finger that slips and scrolls nothing leaves what the app scrolls next to the app: the notes go on after the music. */
async function slippedFaults(page) {
    await page.evaluate(() => {
        const { motiff } = window;
        motiff.playheads({ loop: false, selection: null });
        motiff.playing({ tick: motiff.frames()[1].tick, playing: true, follow: true });
        const notes = document.querySelector("#pages");
        const touch = new Touch({ identifier: 1, target: notes, clientX: 400, clientY: 500 });
        const send = (type, touches) => notes.dispatchEvent(new TouchEvent(type, { bubbles: true, touches, changedTouches: [touch] }));
        send("touchstart", [touch]);
        send("touchmove", [touch]);
        send("touchend", []);
        motiff.reveal({ start: motiff.firstTickOn({ page: 3 }) });
    });
    // Longer than the pause after a touch.
    await page.waitForTimeout(4600);
    const far = await page.evaluate(() => {
        const { motiff } = window;
        const last = motiff.frames().at(-1).tick;
        const was = window.scrollY;
        motiff.playing({ tick: last, playing: true, follow: false });
        return was;
    });
    await page.waitForTimeout(800);
    return await page.evaluate((was) => window.scrollY > was + 1, far) ? [] : ["a finger that slipped stopped the sheet from following the music"];
}

/** What went wrong with the sheet moved by hand; `open` opens the score's page in a page of the browser's. */
export async function byHandFaults(browser, open) {
    const shown = await laid(1050);
    const run = async (view, look) => {
        const page = await browser.newPage({ viewport: view.room, hasTouch: true });
        await open(page);
        await page.evaluate(({ shown, view }) => {
            window.told = [];
            window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
            window.motiff.pageView(view);
            window.motiff.show(shown);
        }, { shown, view });
        const faults = await look(page);
        await page.close();
        return faults.map((fault) => `${view.turning}, ${view.size}, ${view.room.width} wide: ${fault}`);
    };
    const looks = VIEWS.flatMap((view) => [run(view, (page) => ledFaults(page, view.turning)), run(view, (page) => heldFaults(page, "page")),
        run(view, (page) => heldFaults(page, "stretch"))]);
    return (await Promise.all([...looks, run(VIEWS[0], fingerFaults), run(VIEWS[0], slippedFaults)])).flat();
}
