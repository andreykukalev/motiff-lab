// The page scenarios on Linux (tests/contracts/page-scenarios/README.md): the iPad's real pages, src/ipad/App/Web/score.html
// and roll.html over the compiled shared modules, served as the app's bundle lays them out, in Chromium. Every scenario
// runs twice: pressed with the browser's own input (Chrome DevTools Protocol: a pen, a finger or a mouse as a device
// would give them) and with the pointer events the replayer makes, as the WKWebView replay presses
// (PageScenarioTests.swift). Fails with each difference. After `dotnet build src/shared`:
//   node tests/pages/run.mjs [--show] [scenario-id ...]
// Beside them it touches the empty paper round the pages in the app's narrow windows (paper.mjs) and the notes with a finger that slips (slipped-touch.mjs), looks that the phrases'
// words keep off the endings' figures (endings.mjs), the bookmarks' flags off those words (flags.mjs), a label under its bar's number and the systems moved apart for both (sign-rows.mjs), the names of places among them and «Разделить здесь» at the cursor (place-names.mjs), leads a label's word and an edge of the place (label-carry.mjs), and the marks at noteheads and the round's chords off all round them (head-marks.mjs,
// round-chords.mjs), that the reading help names every note and finds every sign (reading-help.mjs), counts the lines it is asked for (count-where.mjs), puts a panel beside the notes (panel-beside.mjs) and the notes on other lines (new-lines.mjs), going there smoothly (lines-motion.mjs), turns, goes to a place and changes the view on the way (travel.mjs), leads the sheet by hand while they play (by-hand.mjs), looks that a piece read at sight comes at either end (ends.mjs), that the cursor's head is off the tempo (cursor-head.mjs), looks that the places the app shows
// are to be seen (shown-places.mjs), that the sheet over the falling notes is across the room (window-sheet.mjs), that the musician's strokes are (ink.mjs), that the stylus shades whole bars (bar-fill.mjs), that the notes in words stand on the margin and a new place is led (margin-notes.mjs), that two places compared stand beat under beat with what differs framed (compared.mjs) and that the picture of the whole piece has the pages' lines
// in its columns and hides what the pages hide (whole-piece.mjs).
// --show prints what each expectation saw (all the messages, the marks it names), to write a scenario from what the page does.
// The browser is Playwright's Chromium, or with PAGES_CHANNEL=chrome the Chrome installed on the machine (CI). Meanwhile
// `fixture.mjs --check` makes the fixtures again and fails the run when a committed one is not what the code makes now.
import { execFile } from "node:child_process";
import { readFileSync, readdirSync } from "node:fs";
import { createServer } from "node:http";
import { basename, extname, join, normalize } from "node:path";
import { fileURLToPath } from "node:url";
import { promisify } from "node:util";
import { chromium } from "playwright-core";
import { besideFaults } from "./panel-beside.mjs";
import { comparedFaults } from "./compared.mjs";
import { countWhereFaults } from "./count-where.mjs";
import { cursorHeadFaults } from "./cursor-head.mjs";
import { fillFaults } from "./bar-fill.mjs";
import { marginNoteFaults } from "./margin-notes.mjs";
import { inkFaults } from "./ink.mjs";
import { newLineFaults } from "./new-lines.mjs";
import { lineMotionFaults } from "./lines-motion.mjs";
import { travelFaults } from "./travel.mjs";
import { byHandFaults } from "./by-hand.mjs";
import { endingFaults } from "./endings.mjs";
import { flagFaults } from "./flags.mjs";
import { signRowFaults } from "./sign-rows.mjs";
import { placeNameFaults } from "./place-names.mjs";
import { tryFaults } from "./tries.mjs";
import { carryFaults } from "./label-carry.mjs";
import { headMarkFaults } from "./head-marks.mjs";
import { readingHelpFaults } from "./reading-help.mjs";
import { roundChordFaults } from "./round-chords.mjs";
import { shownPlaceFaults } from "./shown-places.mjs";
import { paperFaults } from "./paper.mjs";
import { cutFaults } from "./cut-line.mjs";
import { endFaults } from "./ends.mjs";
import { slippedTouchFaults } from "./slipped-touch.mjs";
import { wholePieceFaults } from "./whole-piece.mjs";
import { fallSheetFaults } from "./fall-sheet.mjs";
import { windowSheetFaults } from "./window-sheet.mjs";

const repo = fileURLToPath(new URL("../../", import.meta.url));
const scenarios = join(repo, "tests/contracts/page-scenarios");
const app = join(repo, "src/ipad/App");
const TYPES = { ".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".png": "image/png", ".woff2": "font/woff2", ".json": "application/json" };

/** What the app bundles at the root of its resources, as project.yml lists the app's sources: each by its own name. */
function bundle() {
    const yml = readFileSync(join(app, "project.yml"), "utf8");
    const target = yml.slice(yml.indexOf("\n  MotiffLab:\n"), yml.indexOf("\n  MotiffLabTests:\n"));
    return new Map([...target.matchAll(/^\s+- path: (\S+)\s*$/gm)].map((match) => [basename(match[1]), join(app, match[1])]));
}

/** Serves the bundle as the app's scheme handler does (BundleSchemeHandler): a path under the resources' root. */
function serve(roots) {
    const server = createServer((request, response) => {
        const [top, ...rest] = decodeURIComponent(new URL(request.url, "http://app").pathname).split("/").filter(Boolean);
        const root = roots.get(top);
        const file = root === undefined ? null : normalize(join(root, ...rest));
        try {
            const body = readFileSync(file);
            response.writeHead(200, { "content-type": TYPES[extname(file)] ?? "application/octet-stream" });
            response.end(body);
        } catch {
            response.writeHead(404);
            response.end();
        }
    });
    return new Promise((resolve) => server.listen(0, "127.0.0.1", () => resolve(server)));
}

const MOUSE = { pen: "pen", mouse: "mouse" };

/**
 * A pointer step pressed with the browser's own input as the replayer's `stroke` says: the pen and the mouse as mouse
 * events of that kind, a finger as touches. Every wait is the page's, as the replayer's are: a hold on the page's clock,
 * the first moves with the press until the pointer has left the page's hold, then a frame between moves and after the
 * lifting. A press with no hold is sent whole up to there, a tap with its lifting, without waiting for the page to answer
 * each event: on a slow machine those answers together took longer than the page's hold (#1282).
 */
async function press(page, cdp, step, { down, moves, atOnce, up }) {
    const frame = () => page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => resolve())));
    const touch = (type, point) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: point === null ? [] : [{ x: point.x, y: point.y, radiusX: 10, radiusY: 10, force: 0.5 }] });
    const mouse = (type, point, buttons) => cdp.send("Input.dispatchMouseEvent", { type, x: point.x, y: point.y, button: "left", buttons, clickCount: 1, pointerType: MOUSE[step.pointer] });
    const finger = step.pointer === "touch";
    const start = () => finger ? touch("touchStart", down) : mouse("mousePressed", down, 1);
    const move = (point) => finger ? touch("touchMove", point) : mouse("mouseMoved", point, 1);
    const lift = () => finger ? touch("touchEnd", null) : mouse("mouseReleased", up, 0);
    const together = step.hold ? 0 : atOnce;
    const tap = !step.hold && moves.length === 0;
    await Promise.all([start(), ...moves.slice(0, together).map(move), ...(tap ? [lift()] : [])]);
    if (step.hold) {
        await page.evaluate((ms) => new Promise((resolve) => setTimeout(resolve, ms)), step.hold);
    }
    if (together > 0) {
        await frame();
    }
    for (const point of moves.slice(together)) {
        await move(point);
        await frame();
    }
    if (!tap) {
        await lift();
    }
    await frame();
}

/** Opens a scenario's page in a page of the browser's, once its script is ready, with the replayer in it. */
async function open(page, base, scenario) {
    await page.goto(`${base}/Web/${scenario.page}.html`);
    // A command its script defines, as PageScenarioTests waits for.
    await page.waitForFunction((name) => typeof { score: window.motiff?.show, roll: window.roll?.load, compare: window.compare?.show }[name] === "function", scenario.page);
    await page.addScriptTag({ content: readFileSync(join(repo, "tests/pages/replay.js"), "utf8") });
}

/** One scenario in one way of pressing: the differences found, the page's own errors among them. */
async function play(browser, base, scenario, fixture, input) {
    const page = await browser.newPage({ viewport: scenario.viewport ?? { width: 1024, height: 1366 }, deviceScaleFactor: 2, hasTouch: true });
    const errors = [];
    page.on("pageerror", (error) => errors.push(`page error: ${error.message}`));
    try {
        await open(page, base, scenario);
        if (input === "synthetic") {
            return [...(await page.evaluate(([s, f]) => window.pageScenario.play(s, f), [scenario, fixture])), ...errors];
        }
        const cdp = await page.context().newCDPSession(page);
        const count = await page.evaluate(([s, f]) => window.pageScenario.begin(s, f), [scenario, fixture]);
        const found = [];
        for (let index = 0; index < count; index++) {
            const step = scenario.steps[index];
            if ("pointer" in step) {
                await press(page, cdp, step, await page.evaluate((at) => window.pageScenario.stroke(at), index));
                const fault = await page.evaluate((at) => window.pageScenario.timing(at), index);
                if (fault !== null) {
                    return [`stopped: ${fault}`, ...errors];
                }
            } else {
                found.push(...(await page.evaluate((at) => window.pageScenario.step(at), index)));
                if (show && "expect" in step) {
                    console.log(JSON.stringify(await page.evaluate(() => window.pageScenario.seen())));
                }
            }
        }
        return [...found, ...errors];
    } catch (error) {
        return [`stopped: ${error.message.split("\n")[0]}`, ...errors];
    } finally {
        await page.close();
    }
}

function load(only) {
    return readdirSync(scenarios).filter((name) => name.endsWith(".json")).sort().map((name) => {
        const scenario = JSON.parse(readFileSync(join(scenarios, name), "utf8"));
        return { name, scenario, fixture: JSON.parse(readFileSync(join(scenarios, "fixtures", scenario.fixture), "utf8")) };
    }).filter(({ scenario }) => only.length === 0 || only.includes(scenario.id));
}

/** The fixtures made again beside the run (fixture.mjs --check): what differs from the committed ones, or nothing. */
async function freshness() {
    try {
        await promisify(execFile)(process.execPath, [join(repo, "tests/pages/fixture.mjs"), "--check"], { maxBuffer: 1 << 24 });
        return [];
    } catch (error) {
        return `${error.stdout ?? ""}${error.stderr ?? ""}`.trim().split("\n").filter(Boolean).slice(0, 8);
    }
}

const args = process.argv.slice(2);
const show = args.includes("--show");
const started = Date.now();
const fresh = freshness();
const server = await serve(bundle());
const base = `http://127.0.0.1:${server.address().port}`;
// No overscroll back-navigation: a drag past the first page must fail on its expectation, not by leaving the page.
const browser = await chromium.launch({ channel: process.env.PAGES_CHANNEL || undefined, args: ["--disable-features=OverscrollHistoryNavigation"] });
// Each run in a page of its own, a few at a time; reported in order.
const runs = load(args.filter((arg) => arg !== "--show")).flatMap((entry) => (entry.scenario.chromiumOnly || show ? ["browser"] : ["browser", "synthetic"]).map((input) => ({ ...entry, input })));
const parallel = show ? 1 : Number(process.env.PAGES_PARALLEL) || 4;
let failed = 0;
try {
    const results = new Array(runs.length);
    let next = 0;
    const worker = async () => {
        while (next < runs.length) {
            const at = next++;
            const { scenario, fixture, input } = runs[at];
            results[at] = await play(browser, base, scenario, fixture, input);
        }
    };
    await Promise.all(Array.from({ length: parallel }, worker));
    runs.forEach(({ name, scenario, input }, at) => {
        const found = results[at];
        failed += found.length > 0 ? 1 : 0;
        console.log(`${found.length === 0 ? "ok  " : "FAIL"} ${scenario.id} (${scenario.protects.join(", ")}) · ${input} input · ${name}`);
        for (const line of found) {
            console.log(`       ${line}`);
        }
    });
    const opened = (page, name = "score") => open(page, base, { page: name });
    const looks = [
        { says: "the empty paper answers a touch to the edges of the room (E-paper-14, E-paper-21) · paper.mjs", faults: paperFaults },
        { says: "a finger that slipped or was held touches the notes and the paper all the same (E-touch-1) · slipped-touch.mjs", faults: slippedTouchFaults },
        { says: "the line worked on keeps its height, or the first system stays the first, as a panel beside the notes comes and goes (#1351, E-paper-15) · panel-beside.mjs", faults: besideFaults },
        { says: "the bar the view began at stays at its top on other lines (E-lines-15) · new-lines.mjs", faults: newLineFaults },
        { says: "on their way to other lines the notes go from what was seen to where they stand, the line with the cursor or the place in every frame (E-lines-19…23) · lines-motion.mjs", faults: lineMotionFaults },
        { says: "the sheet goes to another page, place or view from what was seen to what is there, and no touch on the way makes it jump (E-motion-1…5) · travel.mjs", faults: travelFaults },
        { says: "the sheet led by the map, an arrow or a finger stays until the next Play or the way back to the cursor (E-piecemap-3, E-piecemap-4) · by-hand.mjs", faults: byHandFaults },
        { says: "with the panels away no system is cut at the foot of the notes (E-paper-26) · cut-line.mjs", faults: cutFaults },
        { says: "a piece read at sight comes at its first screen or its last, says where it ends, and a turn past an end moves nothing (E-inturn-1, 3) · ends.mjs", faults: endFaults },
        { says: "the standing cursor's head lies on no tempo (E-pagecursor-10) · cursor-head.mjs", faults: cursorHeadFaults },
        { says: "a phrase's words keep off an ending's figure (E-repeats-1) · endings.mjs", faults: endingFaults },
        { says: "a bookmark's flag stands at its place, by the phrase's number or alone (NT-02) · flags.mjs", faults: flagFaults },
        { says: "over one bar the label is nearest to the notes and the phrase's number over it, the systems moved apart for them (#1253) · sign-rows.mjs", faults: signRowFaults },
        { says: "a try that stands in the piece has its plate and its dashed line, and touches of the plate reach Swift (#1148) · tries.mjs", faults: tryFaults },
        { says: "two places stand beat under beat, what differs in ink inside its frame, the same bars folded where all does not fit (#1454) · compared.mjs", faults: comparedFaults },
        { says: "a named place stands by its name between the label and the number and a touch chooses it, and the tool divides a phrase at the cursor (#1433, #1446) · place-names.mjs", faults: placeNameFaults },
        { says: "a label's word held is led to other bars, or within its own, and an edge of the place by its ring (#1434, #1302) · label-carry.mjs", faults: carryFaults },
        { says: "names and digits at noteheads keep clear of notes, signs and each other (E-fingers-23, 25) · head-marks.mjs", faults: headMarkFaults },
        { says: "a name stands at every note and on none, and each sign listed has its picture and its tap (IN-28, IN-31) · reading-help.mjs", faults: readingHelpFaults },
        { says: "«Начало страницы» counts the first line of each page or the strip's top one, and from a change to its line's end (TL-03) · count-where.mjs", faults: countWhereFaults },
        { says: "the round's chords lie on no number, sign or note (E-chords-14) · round-chords.mjs", faults: roundChordFaults },
        { says: "the places the app shows are framed on the notes and the first is on the screen (E-beginning-5, E-links-3) · shown-places.mjs", faults: shownPlaceFaults },
        { says: "the musician's strokes are to be seen on the notes in the kit's colours, and not where they are hidden (E-stylus-24) · ink.mjs", faults: inkFaults },
        { says: "the stylus shades the bars it is led over whole, a tap one bar, and they are to be seen (E-stylus-34) · bar-fill.mjs", faults: fillFaults },
        { says: "a note in words stands left of its system and brace, over no notes, a place is led from anywhere (B-67, ST-10) · margin-notes.mjs", faults: marginNoteFaults },
        { says: "the picture of the whole piece has the notes' own lines whole in their columns, and leaves out the hidden notes and nothing else (E-whole-1, E-whole-7) · whole-piece.mjs", faults: wholePieceFaults },
        { says: "the sheet over the falling notes is one page across the room, and a last page alone stands in the middle (E-large-15, E-large-27) · window-sheet.mjs", faults: windowSheetFaults },
        { says: "over the falling notes stand two whole lines of those on the screen, held, led and played as the panel has them (E-fall-20…24) · fall-sheet.mjs", faults: fallSheetFaults },
    ];
    for (const { says, faults } of looks) {
        const found = await faults(browser, opened);
        failed += found.length > 0 ? 1 : 0;
        console.log(`${found.length === 0 ? "ok  " : "FAIL"} ${says}`);
        for (const line of found) {
            console.log(`       ${line}`);
        }
    }
    const stale = await fresh;
    failed += stale.length > 0 ? 1 : 0;
    console.log(`${stale.length === 0 ? "ok  " : "FAIL"} the fixtures are what fixture.mjs makes from the code now · fixture.mjs --check`);
    for (const line of stale) {
        console.log(`       ${line}`);
    }
    // What a scenario records but Andrei has not settled (README.md, "Questions"): shown on every run until answered.
    for (const { scenario } of runs.filter((run) => run.input === "browser")) {
        scenario.steps.forEach((step, index) => step.question && console.log(`?    ${scenario.id} step ${index + 1}: ${step.question}`));
    }
} finally {
    await browser.close();
    server.close();
}
console.log(`${failed === 0 ? "All page scenarios hold" : `${failed} page scenario runs failed`} (${((Date.now() - started) / 1000).toFixed(1)} s)`);
process.exitCode = failed === 0 ? 0 : 1;
