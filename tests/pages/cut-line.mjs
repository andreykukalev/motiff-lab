// Only whole systems at the foot of the notes while the panels are away (kit rules, «Только целые строки»; canvas BP-11;
// E-paper-26): clean paper over the system the foot cuts, wherever the notes were scrolled to, a touch of it the paper's, and
// the next screen beginning with that system. So it is in sight-reading (E-sight-5). The rule: tests/shared/cut-line.test.mjs. Run by run.mjs.
import { piece } from "./panel-beside.mjs";

/** The notes' room of an 11-inch iPad: portrait, and landscape, where «Лентой» lays two pages to a row. */
const ROOMS = [{ width: 834, height: 990 }, { width: 1194, height: 662 }];
const VIEWS = [{ turning: "pages", size: "width" }, { turning: "scroll", size: "page" }];
const SCROLLS = [0, 37, 180, 260];

/** The notes at rest: past the time the paper waits. */
const rest = (page) => page.evaluate(() => {
    const wait = Number.parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--t-base"));
    return new Promise((done) => setTimeout(() => requestAnimationFrame(() => done()), wait + 120));
});

/**
 * What of the systems in view is seen, in the window's pixels: each from top to foot, whether the view's foot cuts it, and
 * whether paper lies over its middle or over any of a whole one.
 */
const seen = (page) => page.evaluate(() => {
    const slack = Number.parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--polka-space-sm"));
    const papers = [...document.querySelectorAll("body > .cut-line:not([hidden])")].map((paper) => paper.getBoundingClientRect());
    return [...document.querySelectorAll("#pages g.system")].flatMap((system, line) => {
        const box = system.getBoundingClientRect();
        const { top, bottom } = window.motiff.wholeLine({ line });
        const [from, to] = [top - window.scrollY, bottom - window.scrollY - slack];
        if (box.right <= 0 || box.left >= innerWidth || to <= 0 || from >= innerHeight) {
            return [];
        }
        const x = (box.left + box.right) / 2;
        const over = papers.filter((paper) => paper.left <= x && paper.right >= x);
        return [{ line, whole: from >= -1 && to <= innerHeight, cut: to > innerHeight, from, bare: !over.some((paper) => paper.top < to - 1), hidden: over.some((paper) => paper.top <= from + slack * 2 && paper.bottom >= innerHeight - 1) }];
    });
});

async function faultsAt(page, scroll) {
    await page.evaluate((top) => window.scrollTo({ top, behavior: "instant" }), scroll);
    await rest(page);
    const systems = await seen(page);
    const faults = systems.flatMap(({ line, whole, cut, bare, hidden }) => [
        ...(whole && !bare ? [`system ${line}, whole, has paper over it`] : []),
        ...(cut && !hidden ? [`system ${line} is cut at the foot`] : []),
    ]);
    const cut = systems.find((system) => system.cut);
    return { faults, cut };
}

/** With the panels there nothing is covered; the paper goes as the notes scroll and as the panels come back. */
async function papers(page) {
    return page.evaluate(() => document.querySelectorAll("body > .cut-line:not([hidden])").length);
}

/** A finger drawn from the foot of the notes, where the paper lies, by `by`, and lifted; the notes at rest after it. */
async function drag(page, by) {
    const cdp = await page.context().newCDPSession(page);
    const { width, height } = page.viewportSize();
    const touch = (type, touchPoints) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints });
    const from = { x: width * 0.8, y: height - 8 };
    await touch("touchStart", [from]);
    for (let step = 1; step <= 20; step++) {
        await touch("touchMove", [{ x: from.x + (by.x * step) / 20, y: from.y + (by.y * step) / 20 }]);
        await page.evaluate(() => new Promise((done) => requestAnimationFrame(done)));
    }
    await touch("touchEnd", []);
    await page.waitForTimeout(700);
}

/** A drag that begins on the paper is told of to its end: the paper is back after it, and a page drawn aside stays turned. */
async function dragFaults(page, view, { scroll, width }) {
    const faults = [];
    await faultsAt(page, scroll);
    await page.evaluate(() => {
        window.ended = 0;
        window.addEventListener("touchend", () => window.ended++);
    });
    await drag(page, { x: 0, y: -120 });
    const { faults: after } = await faultsAt(page, await page.evaluate(() => window.scrollY));
    faults.push(...after.map((fault) => `drawn up from the paper: ${fault}`));
    if ((await page.evaluate(() => window.ended)) !== 1) {
        faults.push("a finger drawn from the paper was not told of to its end");
    }
    if (view.turning === "pages") {
        await faultsAt(page, scroll);
        await drag(page, { x: -width * 0.7, y: 0 });
        const aside = await page.evaluate(() => window.scrollX);
        await page.evaluate(() => window.motiff.turn({ by: 0 }));
        await rest(page);
        const stays = await page.evaluate(() => window.scrollX);
        if (aside < width / 2 || Math.abs(stays - aside) > 1) {
            faults.push(`a page drawn aside from the paper stood at ${aside}, then at ${stays}`);
        }
    }
    return faults;
}

/** The labels' signs over the system the foot cuts go with it: none shows over the paper, and none takes a touch. */
async function signFaults(page, { line, scroll }) {
    await faultsAt(page, scroll);
    const onset = await page.evaluate((line) => window.motiff.placeAt({ y: window.motiff.wholeLine({ line }).top + 90 }).key, line);
    const drawn = await page.evaluate((onset) => window.motiff.labelMarks({ labels: [{ onset, end: onset + 480, text: "трудное место", label: "трудное место" }] }), onset);
    const bare = await page.evaluate(() => {
        const paper = Math.min(...[...document.querySelectorAll(".cut-line:not([hidden])")].map((each) => each.getBoundingClientRect().top));
        return [...document.querySelectorAll(".label-sign, .label-mark")].filter((sign) => sign.getBoundingClientRect().top < paper - 0.5).map((sign) => sign.className);
    });
    await page.evaluate(() => window.motiff.labelMarks({ labels: [] }));
    return [...(drawn === 1 ? [] : ["no label was drawn, so nothing was checked"]), ...bare.map((name) => `${name} of the system cut shows over the paper`)];
}

/** So do the frame and the number of each of its bars read with doubts, a high bar's too: here every bar of the piece is one. */
async function doubtFaults(page, { scroll }) {
    await faultsAt(page, scroll);
    const [under, bare] = await page.evaluate(() => {
        const bars = [...new Set(window.motiff.frames().map(({ tick }) => tick))];
        window.motiff.checks({ doubtful: bars.map((tick, index) => ({ tick, bar: index + 1, label: `такт ${index + 1}` })) });
        const paper = Math.min(...[...document.querySelectorAll(".cut-line:not([hidden])")].map((each) => each.getBoundingClientRect().top));
        const numbers = [...document.querySelectorAll(".check-flag")];
        const cut = [...document.querySelectorAll(".check-frame")].map((frame, index) => [frame, numbers[index]].map((sign) => sign.getBoundingClientRect()))
            .filter(([frame]) => (frame.top + frame.bottom) / 2 > paper);
        return [cut.length, cut.flat().filter((box) => box.top < paper - 0.5).length];
    });
    await page.evaluate(() => window.motiff.checks({}));
    return [...(under > 0 ? [] : ["no bar in doubt under the paper, so nothing was checked"]), ...(bare > 0 ? [`${bare} frames and numbers of bars in doubt show over the paper`] : [])];
}

/** A sign over the first page's first system is not the next page's in «Лентой»: with it the paper lies where it lay without. */
async function farSignFaults(page) {
    const laid = async () => {
        const tops = [];
        for (let scroll = 0; scroll <= 1400; scroll += 200) {
            await faultsAt(page, scroll);
            tops.push(await page.evaluate(() => [...document.querySelectorAll(".cut-line:not([hidden])")].map((paper) => paper.style.top).join()));
        }
        return tops.join(" | ");
    };
    const without = await laid();
    await page.evaluate(() => window.motiff.labelMarks({ labels: [{ onset: 0, end: 480, text: "сексты", label: "сексты" }] }));
    const far = await laid();
    await page.evaluate(() => window.motiff.labelMarks({ labels: [] }));
    return without === far ? [] : [`a sign on the first system moved the paper: ${without} became ${far}`];
}

/** Turned back from `above` over the first page's foot to its top: every system seen on the way stands whole on some screen, but one the first screen's foot cuts. */
async function backFaults(page, above) {
    await faultsAt(page, await page.evaluate((above) => document.documentElement.scrollHeight - window.innerHeight - above, above));
    const met = new Set();
    const whole = new Set((await seen(page)).filter((system) => system.cut).map(({ line }) => line));
    for (let top = Infinity; ; ) {
        for (const system of await seen(page)) {
            (system.whole && system.bare ? whole : met).add(system.line);
        }
        const now = await page.evaluate(() => window.scrollY);
        if (now < 1 || now >= top) {
            return [...(now < 1 ? [] : [`a turn back stayed at ${now}`]), ...[...met].filter((line) => !whole.has(line)).map((line) => `system ${line} is whole on no screen on the way back`)];
        }
        top = now;
        await page.evaluate(() => window.motiff.turn({ by: -1 }));
        await rest(page);
    }
}

/** Sight-reading, with the panels not told away: no system is cut, a turn shows the one covered whole, and out of it the paper is gone. */
async function sightFaults(page, view, { scroll }) {
    await page.evaluate(() => window.motiff.concert({ on: true }));
    const { faults, cut } = await faultsAt(page, scroll);
    if (cut === undefined) {
        faults.push("no system was cut, so nothing was checked");
    } else if (view.turning === "pages") {
        await page.evaluate(() => window.motiff.turn({ by: 1 }));
        await rest(page);
        if (!(await seen(page)).some(({ line, whole }) => line === cut.line && whole)) {
            faults.push(`the next screen does not show system ${cut.line} whole`);
        }
    }
    await page.evaluate(() => window.motiff.concert({ on: false }));
    if ((await papers(page)) !== 0) {
        faults.push("paper left out of sight-reading");
    }
    return faults.map((fault) => `at sight: ${fault}`);
}

/** What went wrong in one view of the notes; `open` as in the other checks. */
async function faultsOf(page, view) {
    const faults = [];
    let checked = null;
    if ((await papers(page)) !== 0) {
        faults.push("paper with the panels in view");
    }
    await page.evaluate(() => window.motiff.onlyWholeLines({ on: true }));
    for (const scroll of SCROLLS) {
        const at = await faultsAt(page, scroll);
        faults.push(...at.faults.map((fault) => `scrolled ${scroll}: ${fault}`));
        checked ??= at.cut && { ...at.cut, scroll };
    }
    if (checked === null || checked === undefined) {
        return [...faults, "no system was cut, so nothing was checked"];
    }
    await faultsAt(page, checked.scroll);
    const { width, height } = page.viewportSize();
    await page.evaluate(() => (window.told.length = 0));
    await page.touchscreen.tap(width / 4, height - 4);
    const told = (await page.evaluate(() => window.told)).flatMap(Object.keys).filter((kind) => ["blank", "place", "chosen", "cleared"].includes(kind));
    if (told.join() !== "blank") {
        faults.push(`a touch of the paper told: ${told.join(", ") || "nothing"}`);
    }
    if (view.turning === "pages") {
        await page.evaluate(() => window.motiff.turn({ by: 1 }));
        await rest(page);
        const next = (await seen(page)).find(({ line }) => line === checked.line);
        if (next === undefined || !next.whole) {
            faults.push(`the next screen does not show system ${checked.line} whole`);
        }
        for (const above of SCROLLS) {
            faults.push(...(await backFaults(page, above)).map((fault) => `back from ${above} over the foot: ${fault}`));
        }
    }
    await page.evaluate(() => window.motiff.turn({ by: -1 }));
    if (view.turning === "scroll") {
        faults.push(...(await farSignFaults(page)));
    }
    faults.push(...(await signFaults(page, checked)), ...(await doubtFaults(page, checked)), ...(await dragFaults(page, view, { ...checked, width })));
    await page.evaluate(() => window.motiff.onlyWholeLines({ on: false }));
    if ((await papers(page)) !== 0) {
        faults.push("paper left with the panels back");
    }
    return [...faults, ...(await sightFaults(page, view, checked))];
}

/** What went wrong in every view and room; `open` opens the score's page in a page of the browser's. */
export async function cutFaults(browser, open) {
    const faults = [];
    const shown = piece();
    for (const room of ROOMS) {
        for (const view of VIEWS) {
            const page = await browser.newPage({ viewport: room, hasTouch: true });
            await open(page);
            await page.evaluate(({ shown, view }) => {
                window.told = [];
                window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
                const kit = { select: "touch", tap: true, handles: false };
                window.motiff.show(shown);
                window.motiff.input({ touch: kit, pen: kit, places: true });
                window.motiff.mode({ name: "select" });
                window.motiff.pageView(view);
            }, { shown, view });
            faults.push(...(await faultsOf(page, view)).map((fault) => `${room.width} × ${room.height}, ${view.turning}: ${fault}`));
            await page.close();
        }
    }
    return faults;
}
