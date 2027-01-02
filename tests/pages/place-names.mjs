// The names of places and «Разделить здесь» on the iPad's score page. A name that is no phrase's stands by hand, with no number, between
// the label nearest to the notes and the phrase's number (canvas F-18, F-25; #1433) on a mini, in a third of the screen and in the low
// room the largest text leaves; it lies on no note and no other sign, the bars stay on their lines, and a touch of it names its place. With the pencil's tool on and the cursor inside
// a phrase a button by the cursor sets a boundary there, over all that is by it and inside the page (canvas F-11; #1446). Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [{ width: 1194, height: 834 }, { width: 1133, height: 744 }, { width: 744, height: 1133 }, { width: 375, height: 1024 }, { width: 1194, height: 600 }];
const STARTS = [0, 3840, 7680, 16_560];
const PHRASES = STARTS.map((tick, index) => ({ number: index + 1, tick, end: STARTS[index + 1] ?? 20_160, name: index === 1 ? "тема снова" : "", label: `${index + 1}` }));
const LABELS = [{ onset: 3840, end: 4560, text: "перелёт левой", label: "Метка" }];
/** Over the label and the number of phrase 2; two that start together inside phrase 3; one alone, longer than its line. */
const NAMES = [
    { onset: 3840, end: 5280, name: "трудный поворот", label: "первое" },
    { onset: 9120, end: 9840, name: "мост", label: "второе" },
    { onset: 9120, end: 11_520, name: "весь переход", label: "третье" },
    { onset: 17_280, end: 19_440, name: "самое длинное имя места, какое только придёт в голову музыканту вечером", label: "четвёртое" },
];
/** Where the cursor rests, and where the boundary offered is: at a phrase's start and past every phrase none. */
const CURSORS = [[1440, 1440], [4000, true], [15_000, true], [17_880, true], [3840, null], [20_640, null]];

/** What is wrong with the names and the button; `open` opens the score's page in a page of the browser's. */
export async function placeNameFaults(browser, open) {
    const faults = await Promise.all(ROOMS.map(async (room) => {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const found = [...await page.evaluate(namesOver, { fixture, phrases: PHRASES, labels: LABELS, names: NAMES }),
            ...await page.evaluate(dividing, { phrases: PHRASES, cursors: CURSORS })];
        await page.close();
        return found.map((fault) => `${room.width} × ${room.height}: ${fault}`);
    }));
    return faults.flat();
}

/** In the page: the names among the other signs, and what a touch of one posts. */
async function namesOver({ fixture: { pages, timemap }, phrases, labels, names }) {
    window.told = [];
    window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
    window.motiff.pageView({ turning: "pages", size: "page" });
    window.motiff.show({ pages, timemap });
    const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ element, text: element.textContent.trim(), box: element.getBoundingClientRect() }));
    const bars = () => boxes("#pages g.system").map(({ element }) => element.querySelectorAll("g.measure").length).join(" ");
    const engraved = bars();
    window.motiff.phraseMarks({ phrases, end: 76_000 });
    window.motiff.labelMarks({ labels });
    window.motiff.bookmarks({ ticks: [], names });
    await document.fonts.ready;
    await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 1 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 1;
    const [named, numbers, tags] = [boxes("body > .phrase-sign.place"), boxes("body > .phrase-sign.number"), boxes("body > .label-sign")];
    const signs = [...named, ...numbers, ...boxes("body > .phrase-sign.name"), ...tags];
    const printed = boxes("#pages :is(g.notehead, g.stem, g.beam, g.accid, g.mNum, g.pgHead text)");
    const wrong = [
        ...signs.flatMap(({ text, box }, index) => signs.slice(index + 1).filter((other) => lies(box, other.box)).map((other) => `«${text}» on «${other.text}»`)),
        ...signs.filter(({ box }) => printed.some((mark) => lies(box, mark.box))).map(({ text }) => `«${text}» on what is printed`),
        ...named.filter(({ box }) => box.right > window.innerWidth || box.width < 20).map(({ text }) => `«${text}» does not show`),
    ];
    if (named.length !== names.length || document.querySelector("body > .phrase-sign.flag") !== null) {
        wrong.push(`${named.length} names, not ${names.length}, or a flag beside one`);
    }
    if (named[0].box.bottom > tags[0].box.top || numbers[1].box.bottom > named[0].box.top || Math.abs(named[0].box.left - numbers[1].box.left) > 1) {
        wrong.push("the number, the name and the label do not stand one over the other");
    }
    if (bars() !== engraved) {
        wrong.push("the bars change their lines");
    }
    for (const [index, { element, box }] of boxes("body > button.place-mark").entries()) {
        if (box.width < 43.5 || box.height < 43.5) {
            wrong.push(`the target of name ${index + 1} is ${box.width} by ${box.height}`);
        }
        element.click();
    }
    const touched = window.told.filter((message) => "placeMark" in message).map((message) => message.placeMark);
    const places = names.map(({ onset, end }) => ({ onset, end }));
    if (JSON.stringify(touched) !== JSON.stringify(places)) {
        wrong.push(`touches of the names post ${JSON.stringify(touched)}`);
    }
    // The musician's digits lift the label, and the name and the number stand over it all the same; a divided phrase chosen moves no line and no name.
    window.motiff.fingering({ notes: [], own: [...document.querySelectorAll("#pages g.note")].map(({ id }, index) => ({ id, text: String(index % 5 + 1) })), suggested: [] });
    const row = (selector) => boxes(selector).map(({ box }) => box);
    if (row("body > .phrase-sign.place")[0].bottom > row("body > .label-sign")[0].top || row("body > .phrase-sign.number")[1].bottom > row("body > .phrase-sign.place")[0].top) {
        wrong.push("with digits at the notes the number, the name and the label do not stand one over the other");
    }
    window.motiff.fingering({ notes: [], own: [], suggested: [] });
    const divided = { ...phrases[2], parts: [{ index: 0, letter: "а", tick: 7680, label: "а" }, { index: 1, letter: "б", tick: 9840, label: "б" }] };
    window.motiff.phraseMarks({ phrases: phrases.with(2, divided), end: 76_000 });
    const stood = () => JSON.stringify([...row("#pages g.staff"), ...row("body > .phrase-sign.place")]);
    const unchosen = stood();
    window.motiff.select({ start: 7680, end: 16_560, phrase: 3 });
    if (stood() !== unchosen) {
        wrong.push("choosing a divided phrase moves the systems or the names");
    }
    window.motiff.select(null);
    window.motiff.phraseMarks({ phrases, end: 76_000 });
    window.motiff.layers({ hidden: ["phrases"] });
    if (getComputedStyle(document.querySelector("body > .phrase-sign.place")).display === "none") {
        wrong.push("the names, which are bookmarks, go with the phrases' layer");
    }
    // Hidden, the names take no room: the number comes down to where it stands without them, and no target is left.
    // The systems close up without the names but not as they are hidden, so it is measured from the label under it.
    const second = () => Math.round(row("body > .label-sign")[0].top - row("body > .phrase-sign.number")[1].top);
    window.motiff.bookmarks({ ticks: [] });
    window.motiff.layers({ hidden: [] });
    const alone = second();
    window.motiff.bookmarks({ ticks: [phrases[1].tick], names });
    const under = second();
    window.motiff.layers({ hidden: ["places"] });
    if (under <= alone || Math.abs(second() - alone) > 1) {
        wrong.push(`the number of phrase 2 stands ${second()} over the label with the names hidden, ${alone} without them, ${under} over them`);
    }
    if (document.querySelector("body > :is(.phrase-sign.place, .phrase-sign.flag, button.place-mark)") !== null) {
        wrong.push("a hidden name or flag is on the page");
    }
    window.motiff.layers({ hidden: [] });
    if (second() !== under || document.querySelectorAll("body > .phrase-sign.place").length !== names.length) {
        wrong.push("the names do not come back where they stood");
    }
    window.motiff.bookmarks({ ticks: [], names });
    return wrong;
}

/** In the page: «Разделить здесь» for each rest of the cursor, and what its touch posts. */
function dividing({ phrases, cursors }) {
    const wrong = [];
    const meets = (one, other) => one.left < other.right && other.left < one.right && one.top < other.bottom && other.top < one.bottom;
    const button = () => document.querySelector("body > button.phrase-divide");
    window.motiff.playheads({});
    window.motiff.playing({ tick: cursors[0][0], playing: false });
    if (button() !== null) {
        wrong.push("the button shows without the tool");
    }
    window.motiff.phraseMarks({ phrases, end: 76_000, tool: true, bars: [], boundary: "Граница", divide: "Разделить здесь" });
    for (const [tick, expected] of cursors) {
        window.motiff.playing({ tick, playing: false });
        const offered = button();
        if ((offered === null) !== (expected === null)) {
            wrong.push(`the cursor at ${tick}: ${offered === null ? "no button" : "a button"}`);
            continue;
        }
        if (offered === null) {
            continue;
        }
        offered.scrollIntoView({ block: "center" });
        const box = offered.getBoundingClientRect();
        const at = Number(offered.dataset.at);
        if (expected === true ? at < tick : at !== expected) {
            wrong.push(`the cursor at ${tick} would divide at ${at}`);
        }
        if (box.left < 0 || box.right > window.innerWidth || box.height < 44 || document.elementFromPoint(box.left + 4 + box.height / 2, box.top + box.height / 2) !== offered) {
            wrong.push(`the button at ${tick} is not all to be touched`);
        }
        if ([...document.querySelectorAll("#pages g.staff > path")].some((line) => meets(box, line.getBoundingClientRect()))) {
            wrong.push(`the button at ${tick} lies on the staves`);
        }
        window.told = [];
        offered.click();
        if (JSON.stringify(window.told.filter((message) => "phraseBoundary" in message)) !== JSON.stringify([{ phraseBoundary: { set: at } }])) {
            wrong.push(`a touch of the button at ${tick} posts ${JSON.stringify(window.told)}`);
        }
    }
    window.motiff.playing({ tick: cursors[0][0], playing: true });
    if (button() !== null) {
        wrong.push("the button shows while the piece plays");
    }
    return wrong;
}
