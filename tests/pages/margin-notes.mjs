// The notes in words on the iPad's score page (canvas B-67; behavior.md, 4.11.5; #1305): each sign left of the system its first bar is on, one
// under another where two stand by one system, the open one's bars framed, pressed by a finger, and none where the app's marks do not show. And
// «Место» of the stylus' palette (ST-10), told by the app's `lead`: a stretch from inside the old place, a tap one bar. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Für Elise has bars of 720 after a pickup of 240. */
const bars = (first, last) => ({ start: 240 + (first - 1) * 720, end: 240 + last * 720 });
const note = (id, first, last, number, open = false) => ({ id, tick: bars(first, last).start, end: bars(first, last).end, number, open, label: `Note ${number}` });

/** What is wrong with the signs and the place; `open` opens the score's page in a page of the browser's. */
export async function marginNoteFaults(browser, open) {
    const page = await browser.newPage({ viewport: { width: 1024, height: 1366 }, hasTouch: true });
    await open(page);
    const faults = [];
    const is = (name, seen, wanted) => {
        if (JSON.stringify(seen) !== JSON.stringify(wanted)) {
            faults.push(`${name}: ${JSON.stringify(seen)}, not ${JSON.stringify(wanted)}`);
        }
    };
    await page.evaluate(({ svg, timemap, lines }) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
        window.motiff.show({ pages: [svg], timemap });
        window.motiff.beats({ lines });
        window.motiff.mode({ name: "select" });
        window.motiff.pageView({ turning: "scroll", size: "width" });
        window.motiff.input({ touch: { select: "touch", tap: true }, pen: { select: "none", tap: false }, places: true });
    }, { svg: fixture.pages[0], timemap: fixture.timemap, lines: fixture.beats });
    const told = async (name) => {
        await page.waitForTimeout(60);
        return page.evaluate((name) => window.told.splice(0).flatMap((message) => message[name] ? [message[name]] : []), name);
    };
    const frames = await page.evaluate(() => window.motiff.frames());

    await page.evaluate((notes) => window.motiff.notes({ notes, highlights: [] }), [note("a", 1, 1, 1), note("b", 2, 3, 2, true)]);
    const seen = await page.evaluate(() => {
        const box = (element) => {
            const { left, top, right, bottom } = element.getBoundingClientRect();
            return { left: left + window.scrollX, top: top + window.scrollY, right: right + window.scrollX, bottom: bottom + window.scrollY };
        };
        const staves = [...document.querySelectorAll(".page :is(g.staff, g.grpSym)")].map(box);
        return { signs: [...document.querySelectorAll(".marker")].map((sign) => ({ ...box(sign), number: sign.textContent, filled: sign.matches(".open") })),
            frames: [...document.querySelectorAll(".note-frame")].map(box), staff: Math.min(...staves.map((staff) => staff.left)) };
    });
    is("the signs and which is open", seen.signs.map(({ number, filled }) => [number, filled]), [["1", false], ["2", true]]);
    is("they stand left of the staves and the brace, whole on the paper", seen.signs.every((sign) => sign.left >= 0 && sign.right <= seen.staff), true);
    is("one under another", seen.signs[1].top >= seen.signs[0].bottom, true);
    is("one frame, round the open one's bars", seen.frames.map((frame) => [Math.abs(frame.left - frames[2].left) < 2, Math.abs(frame.right - frames[3].right) < 2]), [[true, true]]);
    const first = seen.signs[0];
    await page.touchscreen.tap((first.left + first.right) / 2, first.top - 5);
    is("a finger within 44 of the sign", await told("noteMarker"), ["a"]);
    await page.touchscreen.tap((first.left + first.right) / 2, first.bottom - 3);
    is("the foot of a sign over another is its own", await told("noteMarker"), ["a"]);
    const shown = () => page.evaluate(() => [...document.querySelectorAll(".marker, .note-frame")].filter((mark) => mark.checkVisibility()).length);
    is("the signs and the frame show", await shown(), 3);
    for (const [how, command, off, on] of [["the eye closed", "notesOnly", { on: true }, { on: false }], ["the notes hidden", "layers", { hidden: ["notes"] }, { hidden: [] }], ["another key", "inkHidden", { on: true }, { on: false }], ["sight-reading", "concert", { on: true }, { on: false }]]) {
        await page.evaluate(([command, sent]) => window.motiff[command](sent), [command, off]);
        is(how, await shown(), 0);
        await page.evaluate(([command, sent]) => window.motiff[command](sent), [command, on]);
    }
    await page.evaluate(() => window.motiff.notes({ notes: [], highlights: [] }));
    is("none", await shown(), 0);

    const at = (index, share) => ({ x: frames[index].left + (frames[index].right - frames[index].left) * share, y: (frames[index].top + frames[index].bottom) / 2 });
    is("the bar under a point", await page.evaluate((at) => window.motiff.barAt(at), at(3, 0.2)), bars(3, 3));
    await page.evaluate((place) => window.motiff.select(place), { ...bars(1, 2), label: "" });
    const lead = (step, point) => page.evaluate((led) => window.motiff.lead(led), { what: "place", step, ...point });
    await told("chosen");
    await lead("down", at(2, 0.5));
    await lead("move", at(3, 0.99));
    await lead("up", at(3, 0.99));
    const chosen = await told("chosen");
    is("a stretch from inside the old place", chosen.map(({ end, led }) => [end, led]), [[bars(3, 3).end, true]]);
    is("a new one, not its edge moved", chosen[0]?.start > bars(1, 1).start, true);
    await lead("down", at(3, 0.93));
    await lead("up", at(3, 0.93));
    is("a tap", (await told("chosen")).map(({ start, end }) => ({ start, end })), [bars(3, 3)]);
    await page.close();
    return faults;
}
